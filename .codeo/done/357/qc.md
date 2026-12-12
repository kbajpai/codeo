# Issue #357 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/357 |
| Branch | `feat/357-strip-host-credentials-agy-s` |
| Owner | kbajpai |
| Updated | 2026-12-12 |

## Where this stands

Round 1 is clear. Two non-blocking findings are recorded below. The next step is `/codeo:close`.

## Questions

None.

## Notes

- 2026-12-12 — the first full `bash tests/run.sh` exited 1 on `home-guard.test.sh` alone, with an empty log. The same file passed on its own and three times through `bash tests/run.sh home-guard`, nothing in the diff touches `hooks/home-guard.sh` or its fixtures, and a second full run on an untouched checkout passed. During the first run this pass ran `git worktree add`/`remove` in the repository, which may have disturbed it; that is a guess, not a finding, and it is recorded here so a later flake of the same file is recognised.
- 2026-12-12 — the implementer's plan said `grep -c … ` would print at least 4 for Task 1; it prints 3. A plan arithmetic slip with no effect on the code (already in `implement.md`).

## Outcome

### Round 1 — 2026-12-12

Graded base: 89255cffc2f576b1c8c3e74e27a744cb51c6a635

**Scope.** `sync-main.sh --abort-on-conflict`: `the branch already contains origin/main` (exit 0). `git diff origin/main...HEAD --stat`: 11 files changed, 511 insertions(+), 25 deletions(-), of which `.codeo/357/*` are dossiers and `docs/plans/2026-12-12-strip-agy-environment-357.md` is the plan. `overlap.sh 357` printed nothing (exit 0); `overlap.sh --outside 357` printed nothing (exit 0). `scope.sh origin/main HEAD`: `suite shell needed for unclassified paths: .codeo/357/*.md, changelog.d/357.md` then `suite.shell=true`, exit 0. No environment is configured: no step 9.

**Build.** The `shell` suite's build command is `true`: exit 0.

**Tests.** `bash tests/run.sh`, run twice on the graded tree. Run 1: exit 1, `=== FAIL: home-guard.test.sh` with an empty log and `failed: home-guard.test.sh`. `bash tests/home-guard.test.sh` alone: `all cases passed`, exit 0; `bash tests/run.sh home-guard` three times: `all cases passed`. Run 2, on an untouched checkout: `all cases passed`, suite exit 0. See the note under `## Notes`. The diff does not touch `hooks/`, `lib/` or `home-guard`.

**shellcheck.** `shellcheck -S warning scripts/review.sh tests/review.test.sh tests/review-docs.test.sh tests/fixtures/agy/stub-agy.sh`: no output, exit 0. At the default severity the same command exits 1 on info notes SC1091 and SC2016 only; `main` exits 1 the same way. Notes per file, branch against `main`: `scripts/review.sh` 1 and 1, `tests/review.test.sh` 4 and 4, `tests/review-docs.test.sh` 13 and 12, `stub-agy.sh` 0 and 0.

| # | Criterion | Verdict | Settled by |
|---|---|---|---|
| 1 | With `CLAUDE_PROJECT_DIR`, `CLAUDE_PLUGIN_ROOT`, `ANTHROPIC_API_KEY`, `GH_TOKEN`, `GITHUB_TOKEN`, `GH_ENTERPRISE_TOKEN`, `GITHUB_ENTERPRISE_TOKEN` and `CODEO_PROJECT_ROOT` exported, agy sees none of them in `run` or `status` | met | `scripts/review.sh:115-127` `agy_env_strip`, used at `:147` (status) and `:652` (run); `tests/review.test.sh` `run_strips_host_credentials_from_agys_environment` and `status_strips_host_credentials_from_agys_environment`, which dump agy's environment, assert no stripped name and no secret value, with an exported-empty `CLAUDE_EMPTY`; both in the full run's `all cases passed` |
| 2 | `HOME`, `PATH` and an unrelated variable are still visible to agy | met | `assert_agy_env` in the same two cases checks `HOME=`, `PATH=`, `KEEP_ME=kept` and the look-alikes `CLAUDECODE`, `GH_TOKEN_EXTRA` |
| 3 | The agy argument list contains `--disable-slash-commands` on every `run` | met | `scripts/review.sh:80` argv, built once in `run`; `run_disables_slash_commands_at_every_point` asserts exactly one occurrence at qc, plan, issue, triage, wiki, map and tests |
| 4 | `docs/review-engine.md` (including Limits line 215) reflects the stripped environment and `--disable-slash-commands` | met | `docs/review-engine.md` flow diagram line 42, scratch section line 137, Privacy line 199, Limits plan-mode bullet line 211 and the replaced bullet at line 215; pinned by `privacy()` in `tests/review-docs.test.sh` |
| 5 | Existing review tests still pass, and the tests pin both changes | met | full suite run 2 `all cases passed`; the existing `agy_environment_holds_no_codeo_variable_and_no_repo_path`, `run_works_without_timeout_and_never_calls_it_not_installed` and `status_never_exits_non_zero` are in it |
| 6 | `bash tests/run.sh` passes and `shellcheck` is clean | met | `bash tests/run.sh` passed on run 2 (run 1 flaked on an unrelated file, see Tests); `shellcheck -S warning` is clean, the default severity shows only info notes that `main` also shows, one more SC2016 in `tests/review-docs.test.sh` (a false positive on literal backticks) |

**Documentation.** `docs/review-engine.md` describes the stripped environment and the flag in present tense with no issue number; `changelog.d/357.md` carries the numbers. No other page claims agy inherits the session environment (`grep` for `inherits the session` and `still reach agy` over `docs`, `README.md`, `skills`, `lib` found none). One page is narrower than the code, F1.

#### Review

Claude only (no cue), on opus, given the criteria and the diff and not the implementer's account. It re-ran `tests/review-docs.test.sh`, `shellcheck` and seven cases of `tests/review.test.sh` in a throwaway copy: all passed. Its verdict, quoted: ready to merge, no Critical or Important findings. It checked the callers `scripts/doctor.sh`, `scripts/wiki.sh` and `.devcontainer/scripts/devcontainer-start.sh` (contracts unchanged) and the `env -u` ordering ahead of `setsid`, `timeout` and `exec`.

- F1 (non-blocking) — `docs/wiki.md:82`: says `review.sh` removes "every `CODEO_*` variable and `OLDPWD`" from agy's environment, which is still true but now incomplete: `CLAUDE_*`, `ANTHROPIC_*` and the GitHub token variables go too. The plan named `docs/review-engine.md` only, so this is `/codeo:plan`'s gap; a one-line pointer to the review-engine Limits bullet fixes it.
- F2 (non-blocking) — `tests/review-docs.test.sh:100`: one more SC2016 info note (a false positive on literal backticks). `/codeo:implement`'s if anyone wants the count back at 12.
- Nit — `changelog.d/357.md` does not say that `status` now also strips `OLDPWD` and `CODEO_*`; and `docs/review-engine.md:211` says "codeo cannot verify it" twice in one bullet. Neither is a finding.

Set aside by the reviewer, not findings: variables outside the named list (`OPENAI_API_KEY`, `AWS_*`, `NPM_TOKEN`) still reach agy (an allow-list is out of scope, the docs say so); an inherited name that is not a valid shell identifier or an exported `BASH_FUNC_CLAUDE_…` function is not listed by `compgen -e` and is not stripped (far-fetched, a consequence of the named strip); agy can still read `~/.config/gh` as the same user (#342); `status` still runs in the caller's working directory and has the timeout defect (#355); the `brain/` cleanup race; whether the real agy honours the flag (the page says codeo cannot verify it).

**Routing.** No blocking finding: the change meets all six criteria. The two non-blocking findings are recorded and go to `/codeo:triage` after the merge; they do not send the change back. No `/codeo:issue` was filed, and no environment is configured, so there is no lease to release.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-12 — qc round 1: clear, 2 non-blocking · cost: codeo 1.1.1 · 39m · opus-5-5 315k in + 3.2M cached / 13k out · sonnet-5-5 254k in + 3.8M cached / 8k out · time: model 31m40s · tools 5m17s · network 0m00s · engineer 2m15s · idle 0m00s · wall 39m12s · on linux-x86_64
