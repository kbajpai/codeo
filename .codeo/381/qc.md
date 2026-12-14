# Issue #381 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/381 |
| Branch | `fix/381-preserve-docker-desktop-cli-plugins` |
| Owner | kbajpai |
| Updated | 2026-12-14 |

## Where this stands

Round 2 stopped at step 2: merging `origin/main` (#367) conflicts in three files. Verdict: back to `/codeo:implement` to merge `main` in. Nothing is open for the engineer to answer.

## Questions

None.

## Notes

- 2026-12-14 — step 9 does not apply: no shared environment is configured. No `agy` cue, so the review is Claude's alone.

## Outcome

### Round 1 — 2026-12-14

Graded base: 508162f19444ad90cccc09caeb9152d8c69843bd

**Commands and output**
- `sync-main.sh --abort-on-conflict`: `sync-main: the branch already contains origin/main` (exit 0). `overlap.sh 381`: nothing (exit 0).
- `scope.sh origin/main HEAD`: `suite.shell=true` (unclassified paths: the dossiers, `changelog.d/381.md`, `templates/containers.manifest`, `templates/containers/.devcontainer/codeo-serve.sh`), exit 0.
- Build, the `shell` suite's `true`: exit 0.
- `bash tests/run.sh`: 129 of 130 files passed; `failed: wiki-fingerprint.test.sh` (`fingerprint_bounds_the_walk_of_ignored_ignore_files — fast: want [yes] got [no]`), exit 1. The same file run alone: `all cases passed`, exit 0. The branch changes no wiki code (`git diff --stat 508162f..HEAD -- scripts lib` is empty). It is a wall-clock bound that fails under the parallel run, and failed the same way in the implement round's run.
- `containers.sh --check` and `tools/man-embed.sh --check`, run at the same tree in the implement round and unchanged since (`4f64063` is the last code commit): exit 0 and exit 0.

**Criteria**

| # | Criterion | Settled by | Verdict |
|---|---|---|---|
| 1 | macOS `install`/`authorize` write a config with no `credsStore` and `cliPluginsExtraDirs` | `write_docker_config`, called from `write_conf`; `t_install_macos_lists_existing_cli_plugin_dirs`, `…only_the_dirs_that_exist`, `…with_no_plugin_dirs_writes_an_empty_config`, `t_authorize_macos_lists_existing_cli_plugin_dirs` | met |
| 2 | Under that config `docker build` does not invoke `docker-credential-desktop`/the keychain for public images, and buildx stays discoverable | `cliPluginsExtraDirs` (buildx); `tests/serve-live.sh` macOS block (not run) | not yet checkable — only a real Mac proves it, and F1 says the keychain half likely fails |
| 3 | `check` tests Docker under the recorded `PATH`, `DOCKER_HOST`, `DOCKER_CONFIG` and fails clearly | `service_docker`, `check_docker`; `t_check_docker_answers_under_the_recorded_environment`, `…stopped_fails_with_its_message`, `…refuses_a_bad_recorded_*`, `…does_not_inherit_the_terminals_docker_variables` | met |
| 4 | macOS `check` catches a keychain-only `gh` token and points at `--insecure-storage` | `check_gh_token`; `t_check_macos_gh_token_only_in_the_keychain_fails`, `…ignores_gh_token_in_the_terminal` | met |
| 5 | Existing cases pass and new tests cover generation, Docker verification and the `gh` check | the 25 new cases in `tests/serve.test.sh`; `bash tests/run.sh serve` is part of the full run above | met — with the wiki-fingerprint timing failure above, which is not this change's |
| 6 | README and troubleshooting updated; `run.sh`, `containers.sh --check`, `man-embed.sh --check` pass | the diff of `.devcontainer/README.md`, `docs/troubleshooting.md`, `docs/setting-up.md`; the commands above | met for the checks, with the documentation findings F3 and F4; the full suite has the one timing failure |

**Documentation check.** The three pages and `changelog.d/381.md` describe the new behaviour. Two statements are wrong or incomplete (F3, F4).

**Footprint.** `overlap.sh --outside 381` prints `tests/env-allow.tsv`: a path the branch changed that the plan's footprint does not list. Round 1 of the plan, so not blocking by rule (F6).

#### Review

Independent review (opus), over `508162f..b1d7a25`: Ready to merge: No, for F1. Its other findings are F2 to F5 below.

**Findings**

- **F1 — blocking — `/codeo:plan`'s.** `write_docker_config` writes `{}` or `{"cliPluginsExtraDirs":[…]}` (`templates/containers/.devcontainer/codeo-serve.sh:799-808`), and the README says a build "has no credential helper to ask the locked keychain" (`.devcontainer/README.md:347`). The reviewer's reading of the docker/cli source: when a config has no `credsStore`, no `credHelpers` and no `auths`, the CLI looks for `docker-credential-osxkeychain` on `PATH` and uses it, and `serve.conf`'s recorded `PATH` holds the directory Docker Desktop installs it in. A public pull or build then asks the keychain for `https://index.docker.io/v1/` and fails under `sshd` with a locked keychain, which is what criterion 2 rules out. Cause: the plan's Global Constraints fix this config shape, and the code does what the plan says, so the plan is what has to change (for example a non-empty `auths` that turns the detection off, with the exact-bytes tests and the README wording to match). This is the reviewer's reading, not shown on a real Mac; the live probe (`tests/serve-live.sh`, which stubs `docker-credential-osxkeychain` and builds with `--pull --no-cache`) is what settles it, and it has not run.
- **F2 — blocking — `/codeo:plan`'s, until the Mac run.** Task 6, `bash tests/serve-live.sh` on a Mac, has not been run, so criterion 2 is unproved. It is the plan's last task and is the engineer's.
- **F3 — non-blocking — `/codeo:implement`'s.** `.devcontainer/README.md:347` opens "writes an empty Docker config … (`{}`)" and then says the file lists `cliPluginsExtraDirs`; it also says "`codeo serve install` rewrites the config", which on a worker is refused (the fix there is the `uninstall`, `remove` and `add` that `check` names).
- **F4 — non-blocking — `/codeo:implement`'s.** `docs/setting-up.md:98` and README step 7 list the causes of exit 1 without the new `docker:`, `docker buildx:` and `gh token:` failures, and step 7 does not mention the `docker:` line that every platform prints.
- **F5 — non-blocking — `/codeo:implement`'s.** `t_check_docker_does_not_use_the_terminals_path` and the second half of `t_check_worker_runs_the_docker_probe_with_its_own_fix` return early and silently when a real `docker` sits in `/usr/bin`, `/bin`, `/usr/sbin` or `/sbin`, so on most CI hosts they test nothing.
- **F6 — non-blocking — `/codeo:plan`'s.** `tests/env-allow.tsv` is changed (the `CODEO_HOST_ROOT` row) and missing from the footprint's `files:`.
- **F7 — non-blocking — `/codeo:implement`'s.** `check_gh_token` honours the terminal's `GH_CONFIG_DIR` and `XDG_CONFIG_HOME` (`codeo-serve.sh:1144-1146`), which a session under `sshd` normally lacks, and accepts an `oauth_token:` anywhere in `hosts.yml`, whatever host or account it belongs to (line 1153). The plan accepted this heuristic.
- **F8 — non-blocking — owned by neither skill.** `wiki-fingerprint.test.sh` fails on a wall-clock bound under the parallel run and passes alone; this branch touches no code it covers.

No issue was filed for this pass.

**Routing.** F1 means the config the plan fixes may not do what criterion 2 asks, so the plan has to be reconsidered before more code is written. A new plan round should also add `tests/env-allow.tsv` to the footprint (F6) and carry F3, F4, F5 and F7 as tasks if they are to be fixed, and then Task 6 on the Mac.

**Verdict: back to `/codeo:plan`.**

### Round 2 — 2026-12-14

(after implement.md round 2)

**Commands and output**
- `sync-main.sh --abort-on-conflict` (exit 2; the merge was aborted and the tree is as before):
  - `sync-main: conflict: .devcontainer/codeo-serve.sh`
  - `sync-main: conflict: templates/containers.manifest`
  - `sync-main: conflict: templates/containers/.devcontainer/codeo-serve.sh`
- `origin/main` is at `a970720` (#367, `fix: use timeout, then gtimeout, then no bound across the remaining timeout-guarded scripts`), which changes `codeo-serve.sh` and its manifest row, the overlap Q6/Q7 of `plan.md` planned for ("whoever merges second rebases, re-stamps").

The pass stopped here: no build, suites, criteria check or review ran on a tree a merge would replace.

**Criteria**

| # | Criterion | Settled by | Verdict |
|---|---|---|---|
| 1 | macOS `install`/`authorize` write a config with no `credsStore` and `cliPluginsExtraDirs` | — | not yet checkable — pass stopped at step 2 |
| 2 | Under that config `docker build` does not invoke the credential helper / keychain, and buildx stays discoverable | — | not yet checkable — pass stopped at step 2 |
| 3 | `check` tests Docker under the recorded `PATH`, `DOCKER_HOST`, `DOCKER_CONFIG` and fails clearly | — | not yet checkable — pass stopped at step 2 |
| 4 | macOS `check` catches a keychain-only `gh` token and points at `--insecure-storage` | — | not yet checkable — pass stopped at step 2 |
| 5 | Existing cases pass and new tests cover generation, Docker verification and the `gh` check | — | not yet checkable — pass stopped at step 2 |
| 6 | README and troubleshooting updated; `run.sh`, `containers.sh --check`, `man-embed.sh --check` pass | — | not yet checkable — pass stopped at step 2 |

**Findings**

- **F1 — blocking — `/codeo:implement`'s.** The branch does not merge with `origin/main`: `.devcontainer/codeo-serve.sh`, `templates/containers/.devcontainer/codeo-serve.sh` and `templates/containers.manifest` conflict with #367. Resolve against both changes' intent (keep #367's `timeout`/`gtimeout` lookup and this branch's Docker checks), re-stamp with `bash scripts/containers.sh --stamp` and `--force`, and re-run the managed-file checks.

No issue was filed for this pass.

**Verdict: back to `/codeo:implement`.**

## Log

- 2026-12-14 — qc round 1: not clear, back to /codeo:plan (F1, F2) · cost: codeo 1.1.1 · 30m · opus-5-5 617k in + 2.5M cached / 26k out · sonnet-5-5 170k in + 956k cached / 6k out · time: · time: model 26m21s · tools 3m38s · network 0m00s · engineer 0m00s · idle 0m00s · wall 29m59s · on linux-x86_64
- 2026-12-14 — qc round 2: stopped at step 2 (conflict with main), back to /codeo:implement · cost: codeo 1.1.1 · 0m · opus-5-5 347k in + 386k cached / 2k out · time: model 0m19s · tools 0m04s · network 0m00s · engineer 0m00s · idle 0m00s · wall 0m23s · on linux-x86_64
