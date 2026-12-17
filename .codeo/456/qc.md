# Issue #456 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/456 |
| Branch | `feat/456-support-authenticated-github-fetches-clones` |
| Updated | 2026-12-17 |

## Where this stands

Round 1 is closed: back to `/codeo:implement` with F1-F4 (blocking) and the non-blocking F5-F8. Q1 and Q2 are answered. Next step: `/codeo:implement`, then `/codeo:qc` again for round 2.

## Questions

### Q1 — #457 (`codeo gate`) now plans to change the same files this branch changed: proceed, sequence, or re-scope?

**Why it matters:** `overlap.sh 456` printed these lines for #457, which reached `plan` after this issue's own plan found it with no footprint (so it was never raised here):

```
457	.devcontainer/README.md
457	.devcontainer/codeo
457	.devcontainer/codeo.1
457	docs/troubleshooting.md
457	glob:.devcontainer/README.md
457	glob:.devcontainer/codeo
457	glob:.devcontainer/codeo.1
457	glob:docs/troubleshooting.md
457	glob:scripts/doctor.sh
457	glob:templates/containers.manifest
457	glob:templates/containers/.devcontainer/codeo
457	glob:templates/containers/.devcontainer/codeo.1
457	glob:tests/codeo-command.test.sh
457	glob:tests/doctor.test.sh
457	scripts/doctor.sh
457	templates/containers.manifest
457	templates/containers/.devcontainer/codeo
457	templates/containers/.devcontainer/codeo.1
457	tests/codeo-command.test.sh
457	tests/doctor.test.sh
```

#457 is on branch `feat/457-add-codeo-gate-local-serialized`, assigned to kbajpai, at step `plan` (working; next `/codeo:implement`), with no changed paths yet beyond its plan file. Its own footprint already says `beside #456 — the host command template, its man page and manifest, their rendered copies, .devcontainer/README.md, doctor.sh, troubleshooting.md, two test files (Q11)`. None of the shared files is an exclusive resource. The one mechanical friction is the rendered pair: `templates/containers.manifest` stamps (`codeo` 115, `codeo.1` 49 on this branch) and the rendered `.devcontainer/` copies, which whichever branch merges second re-stamps with `scripts/containers.sh --stamp`/`--force` after merging the base.

**Options:**
- *(a) proceed and coordinate.* Grade this branch now; #456 is built and #457 has not started building, so #457 merges `main` (with #456 in it) before or during its implement and re-stamps the rendered files. Matches #457's own `beside #456` answer.
- *(b) sequence after #457.* Hold this branch until #457 merges. #457 has not started implementing, so this would park a finished branch for a whole workflow.
- *(c) re-scope.* Drop this branch's edits to the shared files. Not workable: they carry the feature (the host command, its man page, `doctor.sh`'s remedy).

Recommend (a).

**Answer:**
(a) proceed and coordinate — the engineer's answer.

### Q2 — A held token that GitHub rejects (revoked or expired) now breaks the public install and update: fall back to the public path, or accept it?

**Why it matters:** with a token held, every release file goes through the API and a 401/403 dies (`install.sh` `cli_curl`, template `codeo` `fetch_src`). A stale `gh` session (`gh auth token` still prints the dead token) or an old `GH_TOKEN` in a shell profile therefore stops `install.sh` and `codeo update` for the **public** repository too, and unsetting `GH_TOKEN` does not help because the `gh auth token` fallback finds the same token. Plan Q1 chose "token present → API only" and did not say what a rejected token does, so the code does what the plan says and the gap is the plan's. Whether it blocks the merge depends on whether the engineer wants a public install to survive a dead token.
**Options:**
- *(a) on a 401/403 from the API, retry once on the unauthenticated raw URL;* a private repository still fails (the raw URL 404s) with the existing hint. Public installs survive a dead token. The token is never sent to the raw URL. Authenticated `SHA256SUMS` 404 refusal is unchanged.
- *(b) accept as is,* document in `docs/troubleshooting.md` that a rejected token must be removed (`gh auth logout`, unset `GH_TOKEN`), and keep the finding non-blocking.
- *(c) add an explicit opt-out* (an environment variable that ignores every token), no automatic retry.

Recommend (a). It goes back to `/codeo:plan` only if the engineer wants the plan's Q1 amended; otherwise `/codeo:implement` carries it as an answered question.

**Answer:**
(a) — on a 401/403 from the API, retry once on the unauthenticated raw URL, never sending the token to the raw URL. If that retry also fails (a 404 on a private repository, say), the original 401/403 token hint is kept and the authenticated `SHA256SUMS` refusal is unchanged. No re-plan: `/codeo:implement` carries it with F1-F3 (the engineer's answer).

## Notes

- 2026-12-17 — round 1, step 2: `sync-main.sh --abort-on-conflict` printed `sync-main: the branch already contains origin/main` (exit 0). Q1 answered: proceed and coordinate.
- Findings (independent opus review of `f9532ee..HEAD`, plus this pass; every one points at a line this change touched):
  - **F1 — blocking, `/codeo:implement`'s.** `gh auth token` is called without `--hostname github.com` (install.sh:262/264, templates/containers/.devcontainer/codeo:71/73, templates/containers/.devcontainer/codeo-container.sh:78/80, the shared block). With gh logged in only to a GitHub Enterprise host it returns that host's token, which is then sent as `Authorization: Bearer` to `api.github.com` and forwarded into containers as `GH_TOKEN`; reviewer reproduced it with gh 2.107.0, and this pass read the three call sites. Needs `--hostname github.com` in all three copies and a test that the stub is called with it.
  - **F2 — blocking, `/codeo:implement`'s.** `pipefail-safe.test.sh` fails on `tests/codeo-command.test.sh:1889` and `tests/codeo-command-update.test.sh:654` (full-suite output above); root cause is the pattern the failing check names, an early-exiting `grep -q` reader at the end of a pipe. Acceptance criterion 6 is not met.
  - **F3 — blocking, `/codeo:implement`'s.** `system-path.test.sh` fails on `tests/gh-auth.test.sh:52`: `PATH="$sc/bin:${gh_path:-/usr/bin:/bin}"` puts a system directory into a test PATH, which the repository's own guard forbids. Acceptance criterion 6 is not met.
  - **F4 — blocking, `/codeo:implement`'s (Q2 answered (a): the plan's Q1 left a rejected token unspecified, and the engineer carried the fix here without a re-plan).** A revoked or expired token held in `GH_TOKEN` or `gh` removes the public path: a 401/403 dies in `cli_curl` (install.sh:413) and `fetch_src` (codeo:151), and unsetting `GH_TOKEN` does not help.
  - F5 — non-blocking, `/codeo:plan`'s. `proof_fetch` (codeo:2039) and `ensure_clone` (codeo-container.sh:896) reset the container's own git helpers with `GIT_CONFIG_VALUE_0=` and use only the host token, so a narrowly scoped host token that cannot read the project repository makes `codeo rm N` refuse where it used to succeed.
  - F6 — non-blocking, `/codeo:implement`'s, documentation that says something untrue: install.sh:51-52 (`--help`) still says a release with no `SHA256SUMS` is installed unchecked with a note, which with a token is now a refusal; docs/installing.md:132 says `--cli-only` never looks at `gh`, which line 51 of the same page contradicts; .devcontainer/README.md:166 says an engine that cannot export a build context gives every remote build no hash, no longer true when a token is held.
  - F7 — non-blocking, `/codeo:implement`'s: error messages name `$base/$f` (the raw URL) when the API was used and give no 401/403 token hint (codeo:1109 and the `cmd_update` messages); the invalid-token note is swallowed in `ensure_home`/`ensure_tracker`/branch-mode `upd_fetch` by `2>/dev/null`; with a token on a public repo Docker's build stderr is held in `.export.err` and dropped on success (codeo-container.sh:632).
  - F8 — non-blocking, `/codeo:implement`'s: `t_private_writes_no_gitconfig` (tests/install.test.sh:2612) cannot fail (git and claude are stubs that never write config); `t_block_is_bash32_clean` only greps for bash 4 constructs, nothing runs the block under bash 3.2.
  - F9 — non-blocking, `/codeo:plan`'s: `overlap.sh --outside 456` prints `docs/container-templates.md`, `tests/cmd-mode.test.sh` and `tests/codeo-command-update-2.test.sh`, which `plan.md`'s footprint does not list (first-round plan, so not blocking by rule); a plan round adds them to `files:`.
  - Pre-existing, not a finding: `review.test.sh` fails identically on `origin/main`.

### Round 1 evidence

- Sync: `sync-main: the branch already contains origin/main`; `git merge-base HEAD origin/main` = f9532ee2e10b34de6b7c319687da61f07f1d9b47. `overlap.sh 456` printed nothing after Q1 (#457 raised in Q1).
- Scope: `scope.sh origin/main HEAD` printed `suite.shell=true`. Build: suite `shell` `build` is `true`, exit 0.
- `bash tools/shellcheck.sh`: exit 0, no output. `bash scripts/containers.sh --check`: exit 0.
- `bash tests/run.sh` (full): exit 1, `failed: pipefail-safe.test.sh review.test.sh system-path.test.sh`:
  - `FAIL pipefail-safe codeo-command.test.sh:1889: ! grep -E '^docker exec ' "$cm_dir/calls" | grep -v ' fetch ' | grep -q -- ' -e '` and `codeo-command-update.test.sh:654: ! grep -v 'GH_TOKEN=unset |$' "$cm_dir/git-env" | grep -q .` — an early-exiting `grep -q` reader at the end of a pipe (this change's tests).
  - `FAIL no_test_writes_a_system_directory_into_a_path: tests/gh-auth.test.sh:52: env -i PATH="$sc/bin:${gh_path:-/usr/bin:/bin}" …` — this change's test puts a system directory in a PATH.
  - `FAIL: run_repo_context_fails_closed_when_a_header_file_cannot_be_removed — exit: want [15] got [127]` in `review.test.sh`: the identical failure occurs on `origin/main` (run in a scratch worktree), so it is not this change's and is not a finding.

## Outcome

### Round 1 — 2026-12-17

Graded base: f9532ee2e10b34de6b7c319687da61f07f1d9b47

The branch already contained `origin/main` (`sync-main: the branch already contains origin/main`), so there is no `Behind:` line. Q1 (overlap with #457) was answered *proceed and coordinate*; Q2 (a rejected token) was answered *retry once on the raw URL*. Commands and output are under `## Notes` → *Round 1 evidence*: `scope.sh` printed `suite.shell=true`; the `shell` suite's `build` is `true` (exit 0); `bash tools/shellcheck.sh` exit 0; `bash scripts/containers.sh --check` exit 0; `bash tests/run.sh` exit 1 (`failed: pipefail-safe.test.sh review.test.sh system-path.test.sh`, `review.test.sh` identical on `origin/main`). The independent review was Claude's alone (opus, no agy cue), unlabelled; its findings are F1, F4-F8 below.

| # | Acceptance criterion | Settled by | Verdict |
|---|---|---|---|
| 1 | `install.sh` (default, `--cli-only`, `--plugin-only`) succeeds against a private repository and verifies `SHA256SUMS` without leaking tokens | `tests/install.test.sh` and `tests/gh-auth.test.sh` private-repo cases (passed in the full suite run) | met — with F1 raised separately: a GitHub Enterprise `gh` token is chosen for `api.github.com` |
| 2 | `codeo update` and `ensure_home` fetch helpers, `codeo`, `codeo.1`, `SHA256SUMS` from a private repository when authenticated, public unauthenticated fallback preserved | `tests/codeo-command.test.sh`, `tests/codeo-command-update.test.sh`, `tests/codeo-command-update-2.test.sh` (passed apart from the two F2 lines) | met for no token (argv unchanged); a rejected token removes the public path (F4) |
| 3 | Container builds and in-container clones succeed for a private repository without writing credentials into image layers, build args, labels | `tests/host-launch.test.sh` (stubbed docker); reviewer traced `record_of`, `fetch_context_git`, `ensure_clone` | met — real Docker behaviour of the export destination is unverified here |
| 4 | `plugins.sh` and `install.sh` configure git auth cleanly before installing from a private marketplace | `tests/devcontainer.test.sh` `plugins_*` and `tests/install.test.sh` | met |
| 5 | `docs/setting-up.md`, `docs/installing.md`, `docs/updating.md`, `.devcontainer/README.md` reflect private-repo support | the diff of those pages, `tests/install.test.sh` `t_docs_describe_private_repositories` | met — with untrue statements recorded as F6 |
| 6 | `bash tests/run.sh`, `tools/shellcheck.sh`, `bash scripts/containers.sh --check` pass | the three commands under Round 1 evidence | not met — `tests/run.sh` fails on `pipefail-safe.test.sh` (F2) and `system-path.test.sh` (F3) |

**Findings.** F1 (blocking): `gh auth token` without `--hostname github.com` in the shared block of `install.sh` and both templates. F2 (blocking): two early-exiting `grep -q` readers in `tests/codeo-command.test.sh:1889` and `tests/codeo-command-update.test.sh:654`. F3 (blocking): a system directory in the PATH at `tests/gh-auth.test.sh:52`. F4 (blocking): a rejected token must retry once on the raw URL, keeping the 401/403 hint and the `SHA256SUMS` refusal (Q2). Non-blocking: F5 (the `rm` proof fetch resets the container's own git helpers, `/codeo:plan`'s design), F6 (three statements now untrue), F7 (messages name the wrong URL, swallowed invalid-token note, dropped Docker output), F8 (two tests that cannot fail), F9 (three paths outside the footprint, `/codeo:plan`'s on a first-round plan). No issue was filed for this pass.

Send back to `/codeo:implement`: add `--hostname github.com` to all three copies with a test on the stub's arguments; repair the two `pipefail-safe` lines and the `gh-auth.test.sh` PATH; implement the Q2 retry in `cli_curl` (`install.sh`) and `fetch_src` (template `codeo`) with tests (token never on the raw argv, hint preserved on a second failure, authenticated `SHA256SUMS` 404 still refused); correct the F6 statements; and take F7-F8 while the code is open. Re-stamp and re-render the templates, then `/codeo:qc` runs round 2 from step 0.

**Verdict: back to `/codeo:implement`.**


## Log

- 2026-12-17 — Q1 raised (overlap with #457) · cost: codeo 1.2.0 · 1m · opus-5-5 160k in + 726k cached / 3k out · time: model 0m27s · tools 0m15s · network 0m01s · engineer 0m00s · idle 0m00s · wall 0m43s · on linux-x86_64
- 2026-12-17 — round 1 checked, Q2 raised (findings F1-F9 in Notes) · cost: codeo 1.2.0 · 33m · opus-5-5 333k in + 5M cached / 42k out · sonnet-5-5 190k in + 3.3M cached / 12k out · time: model 2m07s · tools 27m43s · network 0m11s · engineer 3m11s · idle 0m00s · wall 33m12s · on linux-x86_64
- 2026-12-17 — Q2 answered, round 1 closed: back to /codeo:implement · cost: codeo 1.2.0 · 42m · opus-5-5 333k in + 5M cached / 42k out · sonnet-5-5 194k in + 4.4M cached / 19k out · time: model 2m49s · tools 27m46s · network 0m13s · engineer 11m06s · idle 0m00s · wall 41m54s · on linux-x86_64
