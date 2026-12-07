# Issue #298 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/298 |
| Branch | `docs/298-correct-stale-doc-statements-left` |
| Updated | 2026-12-07 |

## Where this stands

Round 6 graded the merged tree: no blocking finding. F14 and F15 are fixed; the reviewer's remaining items are non-blocking wording (F18-F21), and `init.test.sh` still fails on this host's image (F4, the engineer's). Clear, forward to `/codeo:close`.

## Questions

None.

## Notes

None.

## Outcome

### Round 1 — 2026-12-07

**Scope.** `sync-main.sh --abort-on-conflict` exited 2; the merge was aborted and the tree is as before:

```
sync-main: conflict: templates/containers.manifest
sync-main: conflict: tests/manpage.test.sh
```

`origin/main` gained `3299d5a docs: document every CODEO_* variable the code reads, and test for it (#301) (#304)`, which changes `templates/containers/.devcontainer/codeo.1` (stamp 18 to 19), `templates/containers/.devcontainer/codeo` (42 to 43), `templates/containers.manifest`, `tests/manpage.test.sh`, `docs/setting-up.md` and `.devcontainer/README.md`. This branch gave the same two templates the same stamps, so the manifest conflicts on both lines. `tests/manpage.test.sh` conflicts on the `cases=( … )` array, where both branches add a case. `overlap.sh 298` printed nothing (exit 0); `overlap.sh --outside 298` printed nothing (exit 0). No `Graded base:` line: nothing was graded.

| # | Criterion | Verdict | Settled by |
|---|---|---|---|
| 1 | Every item above is either corrected or reported as already correct. | not yet checkable — pass stopped at step 2 | — |
| 2 | `grep -rn CODEO_OWNER .codeo/overlays templates/overlays` finds no statement that the scripts read it. | not yet checkable — pass stopped at step 2 | — |
| 3 | `.devcontainer/README.md` shows no `codeo-dev:codeo-home` sample output. | not yet checkable — pass stopped at step 2 | — |
| 4 | The man page's list of commands that print `cannot tell who you are` matches what the code does. | not yet checkable — pass stopped at step 2 | — |
| 5 | The test suite passes, including any test that pins a corrected sentence. | not yet checkable — pass stopped at step 2 | — |

**Findings.**

- F1 — blocking, `/codeo:implement`'s: the branch conflicts with `origin/main` in `templates/containers.manifest` and `tests/manpage.test.sh`. Cause: #301 merged first with the same template stamps and a new case in the same `cases=( … )` array. The fix is the one Q1/Q5 recorded: merge `origin/main` (no rebase: history is only added to), keep both `cases=( … )` entries, re-apply this branch's man page sentence on top of #301's page, then `bash tools/man-embed.sh`, `bash scripts/containers.sh --stamp` (the templates move to 20 and 44) and `bash scripts/containers.sh --force`. `docs/setting-up.md` and `.devcontainer/README.md` merged without conflict, but the merge result must be re-checked for the sentences Tasks 4, 5, 6 and 7 changed.

**Verdict: back to `/codeo:implement`.**

### Round 2 — 2026-12-07

Graded base: 3299d5ae5f1a953e43e641187673286c49dc6860

**Scope.** `sync-main.sh --abort-on-conflict` exited 0: `sync-main: the branch already contains origin/main`. `overlap.sh 298` and `overlap.sh --outside 298` printed nothing (exit 0). `scope.sh origin/main HEAD` exited 0: `suite.shell=true`, for the unclassified paths `templates/containers.manifest`, `templates/containers/.codeo/overlays/cleanup.md`, `templates/containers/.devcontainer/codeo`, `templates/containers/.devcontainer/codeo.1`, `changelog.d/298.md` and `.codeo/298/*`. `git diff origin/main...HEAD --stat`: 22 files, 519 insertions, 23 deletions (the `.codeo/298/` dossiers and the plan included).

**Build.** The `shell` suite's `build` is `true`: exit 0.

**Suite.** `bash tests/run.sh` (the whole `shell` test command): exit 1, one failing file:

```
=== FAIL: init.test.sh
FAIL: doctor's fail lines are not just the ruleset rows, plugin-pin and plugin-allow: … fail image: the image was built from a different Dockerfile than this clone's (image 39f275956c94, built from 220f65b0b28242b51c55a18dcc7e282b71b89c54; clone 84049f81bdbb): rebuild it with codeo home …
failed: init.test.sh
```

Every other test file passed, `manpage`, `man-embed` and `close-removal` included. `init.test.sh` fails the same way on the base commit `e4e8f67` (checked in a scratch worktree during `/codeo:implement` round 1): the doctor's `image` row fails because the container image was built from another Dockerfile than this clone's. That is the engineer's host to rebuild, not this diff.

**Documentation check.** No added product line carries `now`, `no longer`, `yet`, `still` or an issue number (scan of the added lines of `docs/` except `docs/plans/`, `.devcontainer/README.md`, the man page and the overlay seed: no hits). The plan moves seven pages and names each; the diff touches each. One further place carries the same wrong list (`docs/quickstart.md:62`, `.devcontainer/README.md:621`), both covered by the plan's Task 7.

**Independent review** (`opus`, `QC review:`, given the acceptance criteria and the diff only): no Critical, two Important, five Minor; assessment "With fixes". I checked both Important findings against the code before accepting them: `codeo open` reaches `need_login` at `.devcontainer/codeo:1602` and `owner_raw` at `:996`, and `codeo-serve.sh` calls `owner_raw` only in `cmd_install` (:613), `cmd_check` (:693) and, through `init_names`, in the add/remove path (`codeo-pool.sh:152`, `:414`); `skills/init/SKILL.md` step 6 runs the `claim.sh --claimed` check only when `inflight.sh --branches` shows no row for the issue.

| # | Criterion | Verdict | Settled by |
|---|---|---|---|
| 1 | Every item above is either corrected or reported as already correct. | not met — two items are corrected to something still untrue (F2, F3); the other seven items are corrected or reported correct | review `qc-review.md` I1, I2; `docs/troubleshooting.md:104`, `.devcontainer/codeo.1:197` |
| 2 | `grep -rn CODEO_OWNER .codeo/overlays templates/overlays` finds no statement that the scripts read it. | met | `grep -rn CODEO_OWNER .codeo/overlays templates/containers/.codeo/overlays` prints nothing (`templates/overlays` does not exist; the seed is under `templates/containers/.codeo/overlays/`); `tests/close-removal.test.sh:157-160` pins it |
| 3 | `.devcontainer/README.md` shows no `codeo-dev:codeo-home` sample output. | met | `grep -n 'codeo-dev:codeo-home' .devcontainer/README.md` prints only line 365, which names the legacy image as a fact, not a sample; line 140 reads `codeo-dev:codeo-me-home` |
| 4 | The man page's list of commands that print `cannot tell who you are` matches what the code does. | not met — the list omits `open` and names `serve` whole (F2) | `.devcontainer/codeo.1:197` against `.devcontainer/codeo:1602`, `:996`, `codeo-serve.sh:613`/`:693`, `codeo-pool.sh:152`/`:414` |
| 5 | The test suite passes, including any test that pins a corrected sentence. | not met — `init.test.sh` fails; it fails on the base too (F4) | `bash tests/run.sh`: exit 1, `failed: init.test.sh`; `manpage`, `close-removal`, `man-embed` pass |

**Findings.**

- F1 (blocking in round 1) — fixed by `8f6b59f`: the conflict with `origin/main` (#301) is merged; `sync-main.sh` now reports the branch contains `origin/main`.
- F2 — blocking, `/codeo:implement`'s: the `cannot tell who you are` list is still wrong. Cause: the list was decided from `go`/`done` delegation and a reading of `serve` as one command, and `open` was not checked. `codeo open <N>` without `--sandbox` prints the message (`cmd_open` → `need_login`, `.devcontainer/codeo:1602`); of the `serve` verbs only `install`, `check`, `uninstall`, `add` and `remove` ask `gh`, while `hosts`, `authorize`, `deauthorize` and `holds` do not (the reviewer ran `serve hosts` with a stubbed `gh` that exits 1: exit 0, no message). Places: `templates/containers/.devcontainer/codeo.1:197` (and its rendered and embedded copies), `.devcontainer/README.md:621`, `docs/quickstart.md:62`, `changelog.d/298.md`, `tests/manpage.test.sh:147`. The new test pins the incomplete list.
- F3 — blocking, `/codeo:implement`'s: the claim-refusal Fix line (`docs/troubleshooting.md:104`) still sends the usual symptom back into the same refusal. Cause: `/codeo:init` runs `claim.sh --claimed` only when no branch on origin carries `.codeo/<N>/` (`SKILL.md` step 6), so for `claim: #<N> is claimed by <claimant> on <branch> since <date>` there is no dossier to find, and a second `/codeo:init` reaches the same stop, as the issue says. "It finds the named branch by its dossier and resumes it" holds only for the race line (exit 2). The same line's override clause (reviewer M1) overstates what the engineer's words can do for a running workflow (`SKILL.md` :233-239). The fix is by symptom: for the race line, the claimant re-runs `/codeo:init #<N>`; for `is claimed by … on <branch>` and the unreadable claim, delete the named branch (if it exists) and `codeo-claim/<N>` on origin, then run `/codeo:init #<N>` again, or restore the dossier on that branch.
- F4 — non-blocking, pre-existing, the engineer's: `init.test.sh` fails on this host (image built from Dockerfile `39f275956c94`, clone `84049f81bdbb`); rebuild with `codeo home --rebuild`. It fails identically on `e4e8f67`.
- F5 — non-blocking, `/codeo:implement`'s: `docs/container-templates.md:28` describes the `@REPO_SLUG@` use of `codeo-serve.sh` wrongly (the default `CODEO_REPO_URL` written to `serve.conf`, the repository started containers clone; the issue-comment reading is `codeo-pool.sh`'s) and the phrase is garbled; `:31` omits the legacy `<codename>-N` container, the `/workspaces/<codename>-N` clone path and the `<codename> home --rebuild` hint, and does not say whether `<codename>-home` is the container or the image.
- F6 — non-blocking, `/codeo:implement`'s: `docs/troubleshooting.md:50` quotes `sbx exec codeo-<N> …`; the script prints `$sbx`, which is `sbx.exe` or `CODEO_SBX` on some hosts (`.sbx/codeo-sandbox.sh:191-195`).
- F7 — non-blocking, `/codeo:implement`'s: `tests/manpage.test.sh:147` checks the entry with substring `grep -qF`, so `rm` or `list` pass if they appear anywhere; it does not require `open` or `serve add`/`serve remove`. `tests/close-removal.test.sh:160` looks for `CODEO_OWNER` only in the text before `docker rm -f`. Worth fixing together with F2, since that test is rewritten anyway.

Not a finding: `codeo go` and `codeo done` are left off the list; with `gh` signed out they fail at earlier `gh` steps before `owner_raw` (reviewer, declined to judge).

**Verdict: back to `/codeo:implement`.**

### Round 3 — 2026-12-07

Graded base: 4232d898aa146791e5b5892f04747aef69386c21
Behind: merged 1 commit(s) from origin/main before grading

**Scope.** `sync-main.sh --abort-on-conflict` exited 0 after merging `origin/main` (1 commit): `4232d89 fix: make release.sh check --stamp support and the version keys precisely (#303) (#305)`. Also changed on `main`, re-checked against this branch's work, none overlaps a path this branch changes: `tools/release.sh`, `tests/release.test.sh`, `changelog.d/303.md`, `docs/plans/2026-12-07-release-check-stamp-and-keys-303.md`, `.codeo/done/303/*`. `overlap.sh 298` and `overlap.sh --outside 298` printed nothing (exit 0). `scope.sh origin/main HEAD` exited 0: `suite.shell=true`. `git diff origin/main...HEAD --stat`: 22 files, 592 insertions, 25 deletions.

**Build.** The `shell` suite's `build` is `true`: exit 0.

**Suite.** `bash tests/run.sh`: exit 1, one failing file, `init.test.sh` (doctor's `image` row: the image was built from a different Dockerfile than this clone's; also `plugin-pin` and `plugin-allow` rows, whose fixtures the test expects). Every other file passed, `manpage`, `man-embed`, `close-removal` and `release` included. It fails the same way on the base commit `e4e8f67`. `bash scripts/containers.sh --check` and `bash tools/man-embed.sh --check` exit 0.

**Acceptance checks run this pass.**
- `grep -rn CODEO_OWNER .codeo/overlays templates/containers/.codeo/overlays` printed nothing (exit 1); `templates/overlays` does not exist.
- `.devcontainer/README.md:140` reads `codeo-container: building codeo-dev:codeo-me-home from …`; the only other `codeo-dev:codeo-home` is line 365, which names the legacy image as a fact.
- The `cannot tell who you are` list, run against the real `.devcontainer/codeo` with a `gh` stub that exits 1 and a scratch HOME (no docker in this container): `open 5`, `rm 5`, `shell 5`, `serve check`, `serve install` and `serve uninstall` printed the message; `serve hosts`, `serve holds 5`, `go 5`, `done 5` and `update --check` did not; `list`, `home`, `issue 5`, `serve add` and `serve remove` stop earlier on the missing docker or branch here, so they were confirmed by the reviewer and by reading the code (`need_login` at `.devcontainer/codeo:1556`, `:1602`, `:1810`; `owner_raw` in `codeo-serve.sh` and, through `init_names`, in `codeo-pool.sh:152`, `:414`).
- No added product line carries `now`, `no longer`, `yet`, `still` or an issue number (scan of the added lines of `docs/` except `docs/plans/`, `.devcontainer/README.md`, the man page and the overlay seed: no hits).

**Independent review** (`opus`, `QC review:`, given the acceptance criteria and the diff only): 0 Critical, 1 Important, 3 Minor, assessment "not ready to merge" on the Important. I checked it against the code: `need_login` is skipped only when `kind_flag` is `sandbox` (`.devcontainer/codeo:1556` for `shell`, `:1810` for `rm`), so the note that `open`, `rm`, `shell` and `issue` "do not ask for a sandbox" says nothing true about what skips the check.

| # | Criterion | Verdict | Settled by |
|---|---|---|---|
| 1 | Every item above is either corrected or reported as already correct. | not met — one corrected sentence is still untrue (F8); the other items are corrected or reported correct | review `qc-review-3.md` I1; `templates/containers/.devcontainer/codeo.1:197` |
| 2 | `grep -rn CODEO_OWNER .codeo/overlays templates/overlays` finds no statement that the scripts read it. | met | the grep above prints nothing; `tests/close-removal.test.sh` pins it |
| 3 | `.devcontainer/README.md` shows no `codeo-dev:codeo-home` sample output. | met | `.devcontainer/README.md:140` |
| 4 | The man page's list of commands that print `cannot tell who you are` matches what the code does. | not met — the command list is right; its parenthetical on sandboxes is not (F8) | `.devcontainer/codeo.1:197` against `.devcontainer/codeo:1556`, `:1810` |
| 5 | The test suite passes, including any test that pins a corrected sentence. | not met — `init.test.sh` fails; it fails on the base too (F4) | `bash tests/run.sh`: exit 1, `failed: init.test.sh`; `manpage`, `close-removal`, `man-embed` pass |

**Findings.**

- F1 (blocking in round 1) — fixed by `8f6b59f`.
- F2 (blocking in round 2) — the command list: fixed by `e204710`; the list itself now matches the code.
- F3 (blocking in round 2) — the claim-refusal Fix line: fixed by `9c3ff46`.
- F5, F6, F7 (non-blocking in round 2) — fixed by `2e1be01`, `891838b`, `e204710`.
- F4 — non-blocking, pre-existing, the engineer's: `init.test.sh` fails on this host (image Dockerfile hash); rebuild with `codeo home --rebuild`. Unchanged since the base commit.
- F8 — blocking, `/codeo:implement`'s: the parenthetical added to the `CODEO_OWNER` entry says `open`, `rm`, `shell` and `issue` "do not ask for a sandbox" (and `open` "asks only when neither `--sandbox` nor `--container` is given"). That is not what the code does: `rm` and `shell` skip the login check only with `--sandbox` (`.devcontainer/codeo:1556`, `:1810`); `open` asks only when neither `--sandbox` nor `--container` is given; `issue` skips it with `--sandbox` or when `codeo default sandbox` saved the sandbox as the default kind. The reviewer ran `shell 5`, `rm 5` and `open 5` with the stub and got the refusal in each case (exit 1). The wording appears in `templates/containers/.devcontainer/codeo.1:197` (and the embedded and rendered copies, hence a new stamp and manifest line) and `docs/quickstart.md:62`; `.devcontainer/README.md:621` needs the saved-default case for `issue` too (reviewer M).
- F9 — non-blocking, `/codeo:implement`'s, fix with F8: `docs/troubleshooting.md:106` tells the reader to delete "the named branch" for the unreadable claim, but that message (`claim: the claim ref for #<N> cannot be read or its message does not parse`) names no branch; only the claim ref `codeo-claim/<N>` is to be deleted.
- F10 — non-blocking, `/codeo:implement`'s, fix with F8: `docs/setting-up.md:98` lists `home container: not found` among the `serve check` outputs next to the exit-1 causes without saying it exits 0 (`cmd_check` sets the failure only for a missing mount, not for `not found`).

The reviewer's probe `codeo update` overwrote `.devcontainer/codeo` in the working tree; it was restored with `git checkout -- .devcontainer/codeo` and `bash scripts/containers.sh --check` and `git status --short` are clean.

**Verdict: back to `/codeo:implement`.**

### Round 4 — 2026-12-07

Graded base: 4232d898aa146791e5b5892f04747aef69386c21

**Scope.** `sync-main.sh --abort-on-conflict` exited 0: the branch already contains `origin/main`, so no `Behind:` line. `overlap.sh 298` and `overlap.sh --outside 298` printed nothing (exit 0). `scope.sh origin/main HEAD` exited 0: `suite.shell=true` (unclassified paths: the dossier files, `changelog.d/298.md`, `templates/containers.manifest`, the template `codeo`, `codeo.1` and cleanup overlay). `git diff origin/main...HEAD --stat`: 22 files, 651 insertions, 25 deletions. No `invariants-extra` or `wiki-rules` overlay (exit 3); no environment configured.

**Build.** The `shell` suite's `build` is `true`: exit 0.

**Suite.** `bash tests/run.sh`: exit 1, one failing file, `init.test.sh` (`fail image: the image was built from a different Dockerfile than this clone's`, plus the `plugin-pin`, `plugin-allow` and ruleset rows); it fails the same way on the base commit. Every other file passed, `manpage`, `close-removal`, `man-embed` and `containers` included. `bash scripts/containers.sh --check` and `bash tools/man-embed.sh --check` exit 0.

**Acceptance checks run this pass.**
- `grep -rn CODEO_OWNER .codeo/overlays templates/containers/.codeo/overlays` printed nothing (exit 1).
- `.devcontainer/README.md:140` is the `codeo-dev:codeo-me-home` sample; the only other `codeo-dev:codeo-home` is line 365, a statement about the legacy image.
- Round 4's fixes checked against the code: `need_login` is skipped for `rm` and `shell` only with `--sandbox` (`.devcontainer/codeo:1556`, `:1810`), and `issue` takes its kind from `saved_default` when no flag is given (`:1493`), so F8 is fixed; F9 and F10 read correctly against `claim.sh` and `cmd_check`.
- `cmd_uninstall` (`.devcontainer/codeo-serve.sh:672-679`) runs `drop_line` and `rm -f serve.conf docker-config/config.json` before `init_names` asks `gh`; its own comment at line 677 says "the key and serve.conf are gone before this asks gh". The reviewer reproduced it with a `gh` stub that exits 1: `serve: cannot tell who you are: sign in with gh auth login`, exit 1, and both `serve.conf` and the `authorized_keys` line gone.

**Independent review** (`opus`, `QC review:`, given the acceptance criteria and the diff only): 0 Critical, 1 Important, 2 Minor, assessment "with fixes". I checked the Important against the code (above) and it holds.

| # | Criterion | Verdict | Settled by |
|---|---|---|---|
| 1 | Every item above is either corrected or reported as already correct. | met — all nine items are corrected or reported correct; the `serve uninstall` sentence is a criterion 4 matter (F11) | `docs/troubleshooting.md`, `docs/container-templates.md`, `docs/installing.md`, `.devcontainer/README.md:140`, cleanup overlays |
| 2 | `grep -rn CODEO_OWNER .codeo/overlays templates/overlays` finds no statement that the scripts read it. | met | the grep above prints nothing; `tests/close-removal.test.sh` pins it |
| 3 | `.devcontainer/README.md` shows no `codeo-dev:codeo-home` sample output. | met | `.devcontainer/README.md:140` |
| 4 | The man page's list of commands that print `cannot tell who you are` matches what the code does. | met for the man page, whose command list and sandbox qualifiers now match `.devcontainer/codeo:1556`, `:1810`, `:1493`; the README ownership gate (`:621`) and `docs/troubleshooting.md:56-58` still say `serve uninstall` does nothing without a login (F11) | `tests/manpage.test.sh` `case_cannot_tell_list_matches_the_code`; `.devcontainer/codeo-serve.sh:672-679` |
| 5 | The test suite passes, including any test that pins a corrected sentence. | not met — `init.test.sh` fails; it fails on the base too (F4) | `bash tests/run.sh`: exit 1, `failed: init.test.sh` |

**Findings.**

- F8 (blocking in round 3) — fixed by this round's content commit; F9 and F10 (non-blocking in round 3) — fixed in it.
- F4 — non-blocking, pre-existing, the engineer's: `init.test.sh` fails on this host (image Dockerfile hash); rebuild with `codeo home --rebuild`. Unchanged since the base commit.
- F11 — blocking, `/codeo:implement`'s: `.devcontainer/README.md:621` ("print `cannot tell who you are: sign in with gh auth login` and do nothing") and `docs/troubleshooting.md:58` ("exits 1 with nothing touched") name `serve uninstall` among the commands that touch nothing. `codeo serve uninstall` first removes our `authorized_keys` line, `serve.conf` and `docker-config/config.json`, and only then asks `gh`, so with no login it exits 1 having removed the key and config and left the volume. A reader who signed out of `gh` and trusts "nothing touched" loses the service config. Fix: carve `serve uninstall` out of both sentences (it removes the key line and `serve.conf` first and leaves only the volume). The man page entry says only that the commands print the message, so it needs no change.
- F12 — non-blocking, `/codeo:implement`'s, fix with F11: `list` is shown as always asking `gh`, but `cmd_list` calls `need_login` only when `docker` is installed and `docker ps` succeeds (`.devcontainer/codeo:1599-1603`); a host with only `sbx` lists its sandboxes without a login. The wording is in the man page `codeo.1:197` (and renders), `.devcontainer/README.md:621`, `docs/quickstart.md:62` and `docs/troubleshooting.md:58`. Touch it only if the F11 edit makes it cheap; it needs the usual re-embed and re-stamp when the man page changes.
- F13 — non-blocking: `docs/troubleshooting.md:58` says the `pool:` prefix comes only from `serve add` and `remove`; `rm <N>` and `shell <N>` with a non-empty `pool.conf` and no login also print `pool: cannot tell who you are` (`codeo-pool.sh:414`). The sentence predates this change; fix with F11 if convenient.
- Out of scope, worth a follow-up: the stale `CODEO_OWNER` owner-slug text in the `tests/serve-live.sh` header (outside the issue's list and its grep).

**Verdict: back to `/codeo:implement`.**

### Round 5 — 2026-12-07

Graded base: 4232d898aa146791e5b5892f04747aef69386c21

**Scope.** `sync-main.sh --abort-on-conflict` exited 0: the branch already contains `origin/main`, so no `Behind:` line. `overlap.sh 298` and `overlap.sh --outside 298` printed nothing (exit 0). `scope.sh origin/main HEAD` exited 0: `suite.shell=true`. `git diff origin/main...HEAD --stat`: 22 files, 703 insertions, 25 deletions. No `invariants-extra` or `wiki-rules` overlay; no environment configured.

**Build.** The `shell` suite's `build` is `true`: exit 0.

**Suite.** `bash tests/run.sh`: exit 1, one failing file, `init.test.sh` (`fail image: the image was built from a different Dockerfile than this clone's`, plus the `plugin-pin`, `plugin-allow` and ruleset rows); it fails the same way on the base commit. Every other file passed. `bash scripts/containers.sh --check` and `bash tools/man-embed.sh --check` exit 0.

**Acceptance checks run this pass.**
- `grep -rn CODEO_OWNER .codeo/overlays templates/containers/.codeo/overlays` printed nothing (exit 1).
- `.devcontainer/README.md:140` is the `codeo-dev:codeo-me-home` sample; the only other `codeo-dev:codeo-home` is line 365, which names the legacy image.
- Round 5's fixes against the code: `cmd_uninstall` removes its key line, `serve.conf` and `docker-config/config.json` before `init_names` asks `gh` (`.devcontainer/codeo-serve.sh:672-679`), and `cmd_list` asks only after `docker ps` answers (`.devcontainer/codeo:1596-1603`); the README, troubleshooting, quickstart and man page say so. The reviewer ran `open 5` and `list` against a `gh` that exits 1 and traced every command in the list.
- `docs/troubleshooting.md:104` against `skills/init/SKILL.md` step 6 and `scripts/claim.sh:432-439`: after a race (`claim.sh` exit 2) the winner's init succeeded and its workflow is live in the checkout or container that holds the named branch. A second `/codeo:init #<N>` by the claimant finds no stash (`--stash-live` exit 3, `has no stash`), which step 6 reads as a lost-checkout resume when the assignee is the login: it pushes a `resumed … after a lost container` line, repeats the assignee and board writes, detaches the checkout's branch and opens a second worktree of a live workflow (`SKILL.md:233-238`, `:257-259`). The claim's own message says `resume it there` (`claim.sh:438`).

**Independent review** (`opus`, `QC review:`, given the acceptance criteria and the diff only): 0 Critical, 1 Important, 3 Minor, assessment "with fixes". I checked the Important against `SKILL.md` and `claim.sh` (above) and it holds.

| # | Criterion | Verdict | Settled by |
|---|---|---|---|
| 1 | Every item above is either corrected or reported as already correct. | not met — item 7 (the wrong resume instruction) is corrected for the `--claimed` lines but the race-case line now sends the claimant to a harmful re-run (F14) | `docs/troubleshooting.md:104` against `skills/init/SKILL.md:233-238`, `scripts/claim.sh:438` |
| 2 | `grep -rn CODEO_OWNER .codeo/overlays templates/overlays` finds no statement that the scripts read it. | met | the grep above prints nothing; `tests/close-removal.test.sh` pins it |
| 3 | `.devcontainer/README.md` shows no `codeo-dev:codeo-home` sample output. | met | `.devcontainer/README.md:140` |
| 4 | The man page's list of commands that print `cannot tell who you are` matches what the code does. | met | `templates/containers/.devcontainer/codeo.1:197` against `.devcontainer/codeo` (`need_login`, `cmd_list`, `detect_kind`) and `codeo-serve.sh`; `tests/manpage.test.sh` `case_cannot_tell_list_matches_the_code` |
| 5 | The test suite passes, including any test that pins a corrected sentence. | not met — `init.test.sh` fails; it fails on the base too (F4) | `bash tests/run.sh`: exit 1, `failed: init.test.sh` |

**Findings.**

- F11 and F12 (round 4) — fixed by the round 5 content commit. F13 stays open as a non-blocking note (below).
- F4 — non-blocking, pre-existing, the engineer's: `init.test.sh` fails on this host (image Dockerfile hash); rebuild with `codeo home --rebuild`.
- F14 — blocking, `/codeo:implement`'s: `docs/troubleshooting.md:104` says that after a race the claimant, the issue's assignee, runs `/codeo:init #<N>` again and it resumes the branch. The winner's workflow is live, so the re-run records a false `after a lost container` resume and opens a second checkout of it. The plan's Task 2 Step 2 said to run it in the claimant's own checkout; the committed wording dropped that. Fix: for the `is already claimed by` line nothing needs doing: the work goes on in the checkout or container that holds the named branch (the line's own `resume it there`); `/codeo:init` again belongs only where that checkout was lost, and the losing checkout is left with its draft `.codeo/<N>/` to delete. The start-over half (delete the branch and `codeo-claim/<N>`) is unchanged.
- F15 — non-blocking, `/codeo:implement`'s, fix with F14: `docs/quickstart.md:62` lacks the `serve uninstall` exception that README:621 and troubleshooting:58 carry (it has already removed its key line, `serve.conf` and `docker-config/config.json`).
- F16 — non-blocking: `docs/troubleshooting.md:58` names the message prefixes incompletely: `home`, `issue` and `shell` print `codeo-container: cannot tell who you are`, and `rm <N>` and `shell <N>` with a non-empty `pool.conf` print `pool:` (the same sentence as F13). It predates this change.
- F17 — non-blocking: the `issue` qualifier ("does not ask when `codeo default sandbox` saved the sandbox") is loose when `--container` is passed, and `home`, `issue` and `shell` fail on a missing `docker` before asking `gh`; neither is likely to mislead.
- Out of scope, worth a follow-up: the stale `CODEO_OWNER` owner-slug text in the `tests/serve-live.sh` header.

**Verdict: back to `/codeo:implement`.**

### Round 6 — 2026-12-07

Graded base: 4232d898aa146791e5b5892f04747aef69386c21

**Scope.** `sync-main.sh --abort-on-conflict` exited 0: the branch already contains `origin/main`, so no `Behind:` line. `overlap.sh 298` and `overlap.sh --outside 298` printed nothing (exit 0). `scope.sh origin/main HEAD` exited 0: `suite.shell=true`. `git diff origin/main...HEAD --stat`: 22 files, 756 insertions, 25 deletions. No `invariants-extra` or `wiki-rules` overlay; no environment configured.

**Build.** The `shell` suite's `build` is `true`: exit 0.

**Suite.** `bash tests/run.sh`: exit 1, one failing file, `init.test.sh` (`fail image: the image was built from a different Dockerfile than this clone's`, plus the `plugin-pin`, `plugin-allow` and ruleset rows); it fails the same way on the base commit. Every other file passed. `bash scripts/containers.sh --check` and `bash tools/man-embed.sh --check` exit 0.

**Acceptance checks run this pass.**
- `grep -rn CODEO_OWNER .codeo/overlays templates/containers/.codeo/overlays` printed nothing (exit 1); `templates/overlays` does not exist.
- `.devcontainer/README.md:140` is the `codeo-dev:codeo-me-home` sample; the only other `codeo-dev:codeo-home` is line 365, prose about the legacy image.
- The reviewer traced every command in the `cannot tell who you are` list against `.devcontainer/codeo`, `codeo-container.sh`, `codeo-serve.sh` and `codeo-pool.sh` and found the man page, README, quickstart and troubleshooting list correct, including the `serve uninstall` exception and the `list` docker condition; the sandbox refusal messages match `.sbx/codeo-sandbox.sh:430-439`; the claim messages match `scripts/claim.sh:278-279, 435, 438`.
- Round 6's F14 fix against `skills/init/SKILL.md`: the race-case Fix no longer sends the claimant to re-run `/codeo:init` on a live workflow. I confirmed the reviewer's qualifier: step 3 stops any other assignee before step 6 runs (`SKILL.md:95-102`, `:233-239`).

**Independent review** (`opus`, `QC review:`, given the acceptance criteria and the diff only): 0 Critical, 1 Important, 4 Minor, assessment "with fixes". The Important qualifies a sentence whose advice (do not re-run init) is already right, so I record it as non-blocking.

| # | Criterion | Verdict | Settled by |
|---|---|---|---|
| 1 | Every item above is either corrected or reported as already correct. | met | all nine items corrected or reported correct: `docs/troubleshooting.md`, `docs/container-templates.md`, `docs/installing.md`, `docs/setting-up.md`, `docs/quickstart.md`, `.devcontainer/README.md`, the man page, the cleanup overlays; the review accounts for all nine |
| 2 | `grep -rn CODEO_OWNER .codeo/overlays templates/overlays` finds no statement that the scripts read it. | met | the grep above prints nothing; `tests/close-removal.test.sh` pins it |
| 3 | `.devcontainer/README.md` shows no `codeo-dev:codeo-home` sample output. | met | `.devcontainer/README.md:140` |
| 4 | The man page's list of commands that print `cannot tell who you are` matches what the code does. | met | `templates/containers/.devcontainer/codeo.1:197` against `.devcontainer/codeo` (`need_login`, `cmd_list`, `detect_kind`) and `codeo-serve.sh`; `tests/manpage.test.sh` `case_cannot_tell_list_matches_the_code` |
| 5 | The test suite passes, including any test that pins a corrected sentence. | not met in this checkout — `init.test.sh` fails on this host's container image, and fails the same way on the base commit (F4, the engineer's); every test that pins a corrected sentence passes | `bash tests/run.sh`: exit 1, `failed: init.test.sh`; `manpage`, `close-removal`, `man-embed`, `containers`, `readme` pass |

**Findings.**

- F14 and F15 (round 5) — fixed by `aac10f2`; F11, F12 and F8-F10 were fixed in earlier rounds.
- F4 — non-blocking, pre-existing, the engineer's: `init.test.sh` fails on this host (image Dockerfile hash); run `codeo home --rebuild` on the host, then re-run `bash tests/run.sh`. Unchanged since the base commit.
- F18 — non-blocking, `/codeo:implement`'s: `docs/troubleshooting.md` (the race Fix bullet) says a second `/codeo:init` "finds no stash, reads the run as a lost-checkout resume, records a lost-container line and opens a second checkout of the live workflow". That holds only when the person running it is the issue's assignee; for anyone else step 3 stops it first, naming the assignee. The advice not to run it still holds. Qualify with "when you are the issue's assignee".
- F19 — non-blocking: the `--claimed` bullet says the second `/codeo:init` "stops at the same line, whoever runs it"; another assignee stops at step 3 with a different line first. It stops either way.
- F20 — non-blocking: `docs/setting-up.md` step 3 says `serve check` prints "whether `serve.conf` records the login `gh` answers", but it prints a login line only when the login is missing or differs (`codeo-serve.sh:702-709`).
- F21 — non-blocking: the README and quickstart say `serve uninstall` "leaves only the volume"; it never removes `serve.known_hosts` either (`codeo-serve.sh:672-689`).
- F13/F16/F17 (earlier rounds, the `pool:` and `codeo-container:` message prefixes and the `issue --container` qualifier) remain open as non-blocking notes; the reviewer repeats the `pool:` prefix point.
- Out of scope, worth a follow-up issue: the stale `CODEO_OWNER` owner-slug text in the `tests/serve-live.sh` header, and the wording notes F13 and F16-F21 above.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-07 — round 1: stopped at step 2, conflict with origin/main (#301 merged), back to implement · cost: codeo 1.1.0 · 0m · opus-5-5 217k in + 491k cached / 2k out
- 2026-12-07 — round 2: merged tree graded, suite fails only init.test.sh (pre-existing), review found 2 blocking, back to implement · cost: codeo 1.1.0 · 10m · opus-5-5 394k in + 5.3M cached / 26k out · sonnet-5-5 276k in + 1.5M cached / 7k out
- 2026-12-07 — round 3: merged tree graded (main moved by #303), suite fails only init.test.sh (pre-existing), review found 1 blocking, back to implement · cost: codeo 1.1.0 · 11m · opus-5-5 452k in + 5.3M cached / 30k out · sonnet-5-5 26k in + 680k cached / 5k out
- 2026-12-07 — round 4: merged tree graded (main unchanged), suite fails only init.test.sh (pre-existing), review found 1 blocking (serve uninstall "nothing touched"), back to implement · cost: codeo 1.1.0 · 11m · opus-5-5 251k in + 5.3M cached / 20k out · sonnet-5-5 128k in + 1M cached / 5k out
- 2026-12-07 — round 5: merged tree graded (main unchanged), suite fails only init.test.sh (pre-existing), review found 1 blocking (race-case claim Fix), back to implement · cost: codeo 1.1.0 · 6m · opus-5-5 327k in + 4M cached / 23k out · sonnet-5-5 44k in + 1M cached / 7k out
- 2026-12-07 — round 6: merged tree graded (main unchanged), suite fails only init.test.sh (pre-existing), review found no blocking finding, clear · cost: codeo 1.1.0 · 6m · opus-5-5 374k in + 4.4M cached / 23k out · sonnet-5-5 26k in + 760k cached / 3k out
