# Issue #381 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/381 |
| Branch | `fix/381-preserve-docker-desktop-cli-plugins` |
| Owner | kbajpai |
| Updated | 2026-12-14 |

## Where this stands

Round 4 is clear: forward to `/codeo:close`. `main` (#366) is merged and graded; build, the full suite, `containers.sh --check` and `man-embed.sh --check` all exit 0; the independent review found no Critical issue. Four non-blocking findings are recorded. Task 5 (`bash tests/serve-live.sh` on the Mac) is still the engineer\'s.
## Questions

### Q1 — Must the Mac run (Task 5) happen before the verdict, or does the earlier manual proof settle criterion 2?

**Why it matters:** criterion 2 ("under `DOCKER_CONFIG=~/codeo/docker-config`, `docker build` does not invoke `docker-credential-desktop` / the Keychain for public base images, and `docker buildx` plugins remain discoverable") cannot be run in this container. What exists on a real Mac:
- Round 1's `tests/serve-live.sh` run (19 ok, 1 FAIL, 1 skip): config, `buildx` and the `check` lines held; the one FAIL was the probe not exporting the recorded `DOCKER_HOST`, fixed since in `d8b7bf2`.
- The manual keychain test: under `{}` a pull called a stand-in helper; under `{"auths":{"codeo.invalid":{}}}` the same pull called none.
Not yet run: the current script (stamp 61) with the fixed probe. If this stands as settled, the criterion is `met` on that evidence and the verdict can be clear. If the engineer wants the live run first, the criterion is `not yet checkable`, the verdict waits, and the hand-off after your run is `/codeo:qc` again (or `/codeo:close`, if you answer that the recorded run is enough).
**Options:** (a) accept the earlier evidence, clear verdict now, the README's *Per platform → macOS* sentence updated by the engineer's Task 5 commit afterwards · (b) run `bash tests/serve-live.sh` first and answer here with the result. **Recommended:** (b). Copy `.devcontainer/codeo-serve.sh` to `~/codeo/codeo-serve.sh`, run the script, paste the output: it is five minutes, it tests the final script, and it is the only evidence for the fixed probe.

**Answer:**
(a) — accept the earlier evidence and clear the verdict now. (The engineer's words in the session: "Q1 - (a)".)

## Notes

Findings so far in round 3 (they go into the round with the verdict):
- Independent review (opus, `QC review:`): no Critical issue; "ready to merge: with fixes".
- F1 non-blocking, `/codeo:plan`'s (the plan's Task 4 Step 3 dictated the wording): `changelog.d/381.md` says to run `codeo serve install` on every Mac pool host, which `cmd_install` refuses on a named worker; the README and troubleshooting pages give the right path (`uninstall` there, `remove` and `add` on the controller), and the refusal itself names it.
- F2 non-blocking, `/codeo:implement`'s: `check_docker` prints the last non-empty stderr line of `docker info`, which on some Docker versions is `errors pretty printing info`, hiding the socket path. Unverified here (no Docker).
- F3 non-blocking, `/codeo:plan`'s: `check_gh_token` accepts any nested `oauth_token:` in `hosts.yml`, so a second keychain-only account can show a false pass; it also honours the terminal's `GH_CONFIG_DIR`. The plan accepted the heuristic (round 1 Q1).
- F4 non-blocking, `/codeo:implement`'s: README step 6 says `codeo serve check` "never calls `gh`"; `cmd_check` calls `gh api user` for the login. Only the token test avoids `gh`.
- `wiki-fingerprint.test.sh` (`fast: want [yes] got [no]`, an 8-second wall bound) fails in each full run and passes alone. Root cause so far: the bound is wall-clock against a parallel suite; `scripts/wiki.sh` and the test are untouched by this branch (`git diff a970720..HEAD` over both is empty). Not this change's; non-blocking.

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

### Round 3 — 2026-12-14

(after implement.md round 3)

Graded base: a970720664d327acd1c6b02f7ce3e0133ab62cfd

`sync-main.sh --abort-on-conflict`: "the branch already contains origin/main" (exit 0), run at the start and again before this verdict; the graded tree is `9e06fcf` and later commits touch only `.codeo/`.

**Commands and output**
- `overlap.sh 381`: nothing (exit 0). `overlap.sh --outside 381`: nothing (exit 0).
- `scope.sh origin/main HEAD`: `suite.shell=true` (exit 0); the unclassified paths it lists are the dossiers, `changelog.d/381.md`, `templates/containers.manifest` and the template script.
- Build: the `shell` suite's `build` is `true`: exit 0.
- `bash tests/run.sh`: 129 of 130 files passed; `=== FAIL: wiki-fingerprint.test.sh` (`fingerprint_bounds_the_walk_of_ignored_ignore_files — fast: want [yes] got [no]`, an 8-second wall-clock bound), suite exit 1. `bash tests/wiki-fingerprint.test.sh` alone: exit 0. Root cause: a wall-clock bound against a parallel suite; `git diff a970720..HEAD` over `scripts/wiki.sh` and that test is empty. Not this change's; non-blocking, and it has failed the same way in every full run of this issue.
- `bash scripts/containers.sh --check`: exit 0. `bash tools/man-embed.sh --check`: exit 0.
- Overlay rules: `qc invariants-extra` and `qc wiki-rules` exit 3 (none); no invariants file and no shared environment are configured, so step 9 does not apply.

**Criteria**

| # | Criterion | Settled by | Verdict |
|---|---|---|---|
| 1 | `install` and `authorize` write a config with no `credsStore` and `cliPluginsExtraDirs` for existing plugin dirs | `write_docker_config` (`templates/containers/.devcontainer/codeo-serve.sh:801`); `t_install_macos_writes_a_credential_free_docker_config`, `t_install_macos_lists_existing_cli_plugin_dirs`, `t_install_macos_leaves_out_an_unrecordable_plugin_dir`, `t_authorize_macos_lists_existing_cli_plugin_dirs` | met |
| 2 | Under that config `docker build` calls no credential helper or Keychain and `buildx` stays discoverable | `"auths"` placeholder entry (line 809); the live probe in `tests/serve-live.sh`; evidence from the engineer's Mac: round 1's `serve-live.sh` run (config, `buildx` and `check` lines held) and the manual pull test (`{}` called a helper, `{"auths":{"codeo.invalid":{}}}` called none) | met — on the engineer's Mac evidence per Q1 (a); the final script's live run (Task 5) has not been run |
| 3 | `check` tests Docker under the recorded `PATH`, `DOCKER_HOST`, `DOCKER_CONFIG` and fails clearly | `check_docker` (line 1114), `service_docker`; `t_check_docker_answers_under_the_recorded_environment`, `t_check_docker_does_not_use_the_terminals_path`, `t_check_docker_does_not_inherit_the_terminals_docker_variables`, `t_check_docker_stopped_fails_with_its_message`, `t_check_docker_timeout_says_`, `t_check_docker_refuses_a_bad_recorded_{path,docker_host,docker_config}` | met |
| 4 | On macOS `check` detects a `gh` token not usable non-interactively and points at `gh auth login --insecure-storage` | `check_gh_token` (line 1184); `t_check_macos_gh_token_only_in_the_keychain_fails`, `t_check_macos_gh_token_in_hosts_file_passes`, `t_check_macos_gh_token_ignores_gh_token_in_the_terminal`, `t_check_worker_on_macos_gets_the_gh_token_line` | met |
| 5 | Existing cases pass, plus new tests for plugin dirs, Docker verification and the `gh` check | `bash tests/run.sh`: 129 of 130 files, the one failure unrelated and passing alone (see above); the new cases listed in rows 1, 3 and 4, plus `t_check_macos_docker_config_*` and `t_check_macos_bad_docker_config_value_is_reported_once` | met |
| 6 | README and `docs/troubleshooting.md` updated; `run.sh`, `containers.sh --check`, `man-embed.sh --check` pass | `.devcontainer/README.md`, `docs/setting-up.md`, `docs/troubleshooting.md`, `changelog.d/381.md`; `containers.sh --check` and `man-embed.sh --check` exit 0; `run.sh` as above | met |

**Documentation check:** the pages describe the `docker config:`, `docker:`, `docker buildx:` and `gh token:` lines and the `auths` placeholder as the code prints them; troubleshooting still reads `During a workflow (44 entries)`. Added lines hold no "now", "no longer" or issue number (searched). One page sentence is inexact (F4); one changelog line is wrong for workers (F1).

#### Review

Independent review (opus, `QC review:`) of `a970720..9e06fcf` without the dossiers: no Critical issue; "ready to merge: with fixes". It ran `tests/serve.test.sh` (passed) and confirmed the rendered `.devcontainer/codeo-serve.sh` differs from the template only by the `@CODENAME@`/`@REPO_SLUG@` substitution.

**Findings** (none blocking)
- F1 — non-blocking, `/codeo:plan`'s: `changelog.d/381.md` says to run `codeo serve install` on every Mac pool host; `cmd_install` refuses a named worker. The plan's Task 4 Step 3 gave that wording. The README, troubleshooting page and the refusal itself name the right path (`uninstall` on the worker, then `remove` and `add` on the controller).
- F2 — non-blocking, `/codeo:implement`'s: `check_docker` shows the last non-empty stderr line of `docker info`; where Docker ends with `errors pretty printing info` the socket path is hidden. Not reproduced here (no Docker).
- F3 — non-blocking, `/codeo:plan`'s: `check_gh_token` accepts any nested `oauth_token:` in `hosts.yml` and honours the terminal's `GH_CONFIG_DIR`; the plan accepted the heuristic (round 1 Q1).
- F4 — non-blocking, `/codeo:implement`'s: README step 6 says `codeo serve check` "never calls `gh`"; `cmd_check` calls `gh api user`. Only the token test avoids it.
- Earlier rounds' blocking findings: F1 (keychain fallback) (blocking in round 1) — fixed by `17ff448`; F3, F4, F5, F6, F9 (blocking in round 1) — fixed by `e674bd2`, `d8b7bf2` and `2e917ae`; round 2's conflict with `main` (blocking in round 2) — fixed by `33bf92c`.

No issue was filed for this pass; F1–F4 are under `## Notes`' former wording and go to `/codeo:triage` as loose ends once this dossier is archived. Pending for the engineer, not a finding: Task 5, `bash tests/serve-live.sh` on the Mac with the final script, then the README *Per platform → macOS* sentence updated in its own commit.

**Verdict: clear — forward to `/codeo:close`.**

### Round 4 — 2026-12-14

(after implement.md round 4; the send-back from close.md round 1)

Graded base: 35e07b36b8c336d0e6afafef50d3f5fb11105c9d

`sync-main.sh --abort-on-conflict`: "the branch already contains origin/main" (exit 0), at the start and again before this verdict. The graded tree is `f591be6`; `main` is at `35e07b3` (#366).

**Commands and output**
- `overlap.sh 381`: nothing (exit 0). `overlap.sh --outside 381`: nothing (exit 0).
- `scope.sh origin/main HEAD`: `suite.shell=true`.
- Build: the `shell` suite's `build` is `true`: exit 0.
- `bash tests/run.sh`: `all cases passed`, suite exit 0 (the `wiki-fingerprint.test.sh` timing case that failed under load in rounds 1 and 3 passed this time).
- `bash scripts/containers.sh --check`: exit 0. `bash tools/man-embed.sh --check`: exit 0.
- Overlay rules: `qc invariants-extra` and `qc wiki-rules` exit 3 (none), as in round 3; no invariants file and no shared environment are configured, so step 9 does not apply.
- Merge check: against `git show 35e07b3:templates/containers/.devcontainer/codeo-serve.sh` the template removes only the `{}` config lines and the `local` declarations this branch moved; `templates/containers.manifest` differs from `main` in the `codeo-serve.sh` row alone (stamp 54 → 61, new hash).

**Criteria**

| # | Criterion | Settled by | Verdict |
|---|---|---|---|
| 1 | `install` and `authorize` write a config with no `credsStore` and `cliPluginsExtraDirs` for existing plugin dirs | `write_docker_config` (`templates/containers/.devcontainer/codeo-serve.sh:801`); `t_install_macos_writes_a_credential_free_docker_config`, `t_install_macos_lists_existing_cli_plugin_dirs`, `t_install_macos_leaves_out_an_unrecordable_plugin_dir`, `t_authorize_macos_lists_existing_cli_plugin_dirs` | met |
| 2 | Under that config `docker build` calls no credential helper or Keychain and `buildx` stays discoverable | the `"auths"` placeholder entry; `tests/serve-live.sh`'s probe; the engineer's Mac evidence from round 1's live run and the manual pull test, accepted in round 3 Q1 (a) | met — on the engineer's Mac evidence (round 3 Q1 (a)); the final script's live run (Task 5) has not been run |
| 3 | `check` tests Docker under the recorded `PATH`, `DOCKER_HOST`, `DOCKER_CONFIG` and fails clearly | `check_docker`, `service_docker`; `t_check_docker_answers_under_the_recorded_environment`, `t_check_docker_does_not_use_the_terminals_path`, `t_check_docker_does_not_inherit_the_terminals_docker_variables`, `t_check_docker_stopped_fails_with_its_message`, `t_check_docker_timeout_says_`, `t_check_docker_refuses_a_bad_recorded_{path,docker_host,docker_config}` | met |
| 4 | On macOS `check` detects a `gh` token not usable non-interactively and points at `gh auth login --insecure-storage` | `check_gh_token`; `t_check_macos_gh_token_only_in_the_keychain_fails`, `t_check_macos_gh_token_in_hosts_file_passes`, `t_check_macos_gh_token_ignores_gh_token_in_the_terminal`, `t_check_worker_on_macos_gets_the_gh_token_line` | met |
| 5 | Existing cases pass, plus new tests for plugin dirs, Docker verification and the `gh` check | `bash tests/run.sh`: all cases passed, suite exit 0; the new cases listed in rows 1, 3 and 4 plus `t_check_macos_docker_config_*` and `t_check_macos_bad_docker_config_value_is_reported_once` | met |
| 6 | README and `docs/troubleshooting.md` updated; `run.sh`, `containers.sh --check`, `man-embed.sh --check` pass | `.devcontainer/README.md`, `docs/setting-up.md`, `docs/troubleshooting.md`, `changelog.d/381.md`; the three commands exit 0 | met |

**Documentation check:** the pages describe the `docker config:`, `docker:`, `docker buildx:` and `gh token:` lines and the `auths` placeholder as the code prints them; troubleshooting still reads `During a workflow (44 entries)`; added lines hold no "now", "no longer" or issue number. The changelog line in F1 is inexact; F4 below is a page-level inexactness carried from round 3.

#### Review

Independent review (opus, `QC review:`) of `35e07b3..f591be6` without the dossiers: no Critical issue; "ready to merge: with fixes". It ran `containers.sh --check`, `man-embed.sh --check`, `tools/shellcheck.sh` on both copies, `tests/serve.test.sh` and `tests/serve-portable.test.sh` (all passed), and confirmed the rendered `.devcontainer/codeo-serve.sh` differs from the template only by the placeholder substitution.

**Findings** (none blocking)
- F1 — non-blocking, `/codeo:plan`'s (carried from round 3 F1; the plan's Task 4 Step 3 dictated the wording): `changelog.d/381.md` says to run `codeo serve install` on every Mac pool host; `cmd_install` refuses a named worker. The README, troubleshooting page and the refusal itself name the right path (`uninstall` on the worker, then `remove` and `add` on the controller). Both independent reviews raised it; it stays non-blocking because the failing command's own error names the way out.
- F2 — non-blocking, `/codeo:implement`'s: `t_install_macos_writes_a_credential_free_docker_config` (`tests/serve.test.sh:620`) runs with the real `HOME` and `CODEO_HOST_ROOT`, and asserts the exact bytes with no plugin directories; on a machine with `~/.docker/cli-plugins`, `/Applications/Docker.app/...` or `/opt/homebrew/lib/docker/cli-plugins` it fails. Confirmed in `docker_cli_plugin_dirs` (`codeo-serve.sh:788`). CI and this container have none of those directories, so the suite passes here. The fix is the isolation the newer cases use (`HOME="$scratch/hhome" CODEO_HOST_ROOT="$scratch/root"`).
- F3 — non-blocking, `/codeo:plan`'s: `codeo.1` and the `usage` text still describe `check` as reporting the line, `serve.conf` and the volume, and do not mention the Docker, buildx, Docker-config and `gh` token checks. The plan chose not to edit the man page and the criteria name only the README and troubleshooting.
- F4 — non-blocking, `/codeo:plan`'s (carried from round 3 F3, F4): `check_gh_token` follows the terminal's `GH_CONFIG_DIR`/`XDG_CONFIG_HOME` and accepts any nested `oauth_token:`; README step 6 says `check` "never calls `gh`" although `cmd_check` calls `gh api user` for the login.
- Round 3's F2 (the `errors pretty printing info` last line) stands as recorded there; the reviewer here did not raise it.
- Earlier rounds' blocking findings: round 1 F1, F3, F4, F5, F6, F9 (blocking in round 1) — fixed by `17ff448`, `e674bd2`, `d8b7bf2`, `2e917ae`; round 2's conflict with `main` (blocking in round 2) — fixed by `33bf92c`; `/codeo:close` round 1's conflict with `main` after #366 — fixed by `da88076`.

No issue was filed for this pass; the non-blocking findings go to `/codeo:triage` as loose ends once this dossier is archived. Pending for the engineer, not a finding: Task 5, `bash tests/serve-live.sh` on the Mac with the final script (stamp 61), then the README *Per platform → macOS* sentence updated in its own commit.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-14 — qc round 1: not clear, back to /codeo:plan (F1, F2) · cost: codeo 1.1.1 · 30m · opus-5-5 617k in + 2.5M cached / 26k out · sonnet-5-5 170k in + 956k cached / 6k out · time: · time: model 26m21s · tools 3m38s · network 0m00s · engineer 0m00s · idle 0m00s · wall 29m59s · on linux-x86_64
- 2026-12-14 — qc round 2: stopped at step 2 (conflict with main), back to /codeo:implement · cost: codeo 1.1.1 · 0m · opus-5-5 347k in + 386k cached / 2k out · time: model 0m19s · tools 0m04s · network 0m00s · engineer 0m00s · idle 0m00s · wall 0m23s · on linux-x86_64
- 2026-12-14 — qc round 3 graded up to the verdict; Q1 raised · cost: codeo 1.1.1 · 24m · opus-5-5 316k in + 2.8M cached / 17k out · sonnet-5-5 221k in + 1.7M cached / 6k out · time: model 22m50s · tools 1m37s · network 0m00s · engineer 0m00s · idle 0m00s · wall 24m27s · on linux-x86_64
- 2026-12-14 — qc round 3: clear, forward to /codeo:close · cost: codeo 1.1.1 · 39m · opus-5-5 316k in + 2.8M cached / 17k out · sonnet-5-5 227k in + 2.4M cached / 11k out · time: model 23m25s · tools 1m43s · network 0m00s · engineer 14m22s · idle 0m00s · wall 39m30s · on linux-x86_64
- 2026-12-14 — qc round 4: clear, forward to /codeo:close · cost: codeo 1.1.1 · 15m · opus-5-5 451k in + 4M cached / 18k out · sonnet-5-5 33k in + 1.7M cached / 5k out · time: model 14m28s · tools 0m11s · network 0m00s · engineer 0m00s · idle 0m00s · wall 14m39s · on linux-x86_64
