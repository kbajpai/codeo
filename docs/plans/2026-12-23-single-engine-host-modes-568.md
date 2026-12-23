# Single-engine host modes: end-to-end wiring Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** `install.sh`, `codeo update`, the dev container start-up and `codeo go`/`issue`/`home` work with `agy` alone or `claude` alone, and the docs say so.

**Architecture:** The engine is one value, `claude` or `agy`, resolved on the host by the launcher and handed to container scripts as `CODEO_HOST_MODE`. Container scripts ask one new script, `host-mode.sh`. Under `agy` a plugin is installed by cloning the pinned tag and installing that folder, because `agy` cannot install by tag.

**Tech Stack:** bash (launcher 4.3+; `codeo-container.sh` and `install.sh`'s prerequisite section bash 3.2-clean), `jq`, `git`, `agy` 1.6.2, `claude`.

**Spec:** issue #568 and `.codeo/568/plan.md` (Q1-Q5).

```mermaid
flowchart TD
    F["--engine"] --> R{resolve engine}
    E[CODEO_HOST_MODE] --> R
    S["saved: codeo engine"] --> R
    D[auto-detect] --> R
    R -->|"-e CODEO_HOST_MODE=agy"| C[container scripts]
    C --> H[host-mode.sh]
    H -->|claude| P1[claude plugin install]
    H -->|agy| P2["clone pinned tag, agy plugin install"]
    R -->|codeo go| I{engine}
    I -->|claude| I1["claude -p"]
    I -->|agy| I2["agy --print --settings"]
```

## Global Constraints

- **Engine precedence (Q1):** `--engine` > `CODEO_HOST_MODE` > saved `codeo engine` > auto-detect. Auto-detect: `agy` when `ANTIGRAVITY_AGENT` or `ANTIGRAVITY_CONVERSATION_ID` is set, or when `agy` is on `PATH` and `claude` is not; else `claude`. A value other than `claude`/`agy` exits 2.
- **`CODEO_HOST_MODE` is passed into a container only when the engine is `agy`**, only to script execs (start script, home sync, `exec`), never to `codeo shell`: a `claude` started from that shell must not think it is `agy`.
- **Claude mode is unchanged.** Every existing test passes without edits to its assertions, apart from help/usage text.
- **Pin (engineer's correction):** `plugin.repo`, `plugin.ref`, `plugin.sha`, `plugin.allow` are read from `.codeo/config.json` in both modes. The allow-list and sha refusals apply to `agy` installs too.
- **Shared `agy` plugin folder (Q3):** `~/.gemini` is one volume per owner. The last container started installs its project's pin, including a downgrade; `doctor` reports a mismatch.
- **Sandbox (Q5):** `--sandbox` (flag or saved default) with engine `agy` is refused: `codeo: <cmd>: --sandbox does not support agy; use --container`, exit 1.
- **The engine does not travel over `home-launch.sh`** (host service or pool host): that machine uses its own `CODEO_HOST_MODE`, saved engine or auto-detect. `codeo-serve.sh` is not changed. (My call; see Review Focus.)
- **Templates:** edit sources (`templates/containers/.devcontainer/*`, `.devcontainer/scripts/*`), then from the root: `bash tools/man-embed.sh && bash scripts/containers.sh --stamp && bash scripts/containers.sh --force && bash scripts/containers.sh --check`. Seed files (`Dockerfile`, `devcontainer.json`) are edited in both copies by hand. Never edit `SHA256SUMS`, `CHANGELOG.md` or a rendered copy.
- **Tests never call a real `agy` or `claude`.** Only Task 1 does, by hand.
- **Unattended `agy` init runs only in the home container** (decided during implementation, after Task 1; `docs/plans/2026-12-23-agy-headless-init-568-findings.md`). Its `--settings` allows every command and replaces the saved `ask` list with `command(sudo)`; the saved `deny` rules stay, but they stop `agy`'s file tool, not a shell command. **A shell command in the home container can read the container's `gh` token, as in Claude mode.** In host-clone mode `codeo go` under `agy` refuses.
- No invariants document, shared environment or wiki module is configured. The GitHub Wiki is refreshed with `/codeo:wiki` after merge, not by a task.

## Review Focus

1. **`codeo go 42 --engine agy` through a host service:** init runs under `agy`, but the container starts with the service's engine. Expected: documented; `codeo engine agy` on that machine fixes it. (Task 9)
2. **Offline reinstall under `agy`:** the clone fails. Expected: the installed `codeo` stays. (Task 3 test)
3. **`CODEO_HOST_MODE=""`** (from `devcontainer.json`'s `${localEnv:…}` when unset): treated as unset. (Task 2 test)
4. **A `claude` user who also has `agy` as reviewer** runs `install.sh` or `codeo update`: nothing is installed into `agy`. (Task 5 test)
5. **Same version, different `plugin.repo`:** `agy` records no source, so the installed copy must still be replaced. (Task 3 test)

---

### Task 1: Prove the `agy` headless behaviour (by hand, no product code)

**Files:** Create `docs/plans/2026-12-23-agy-headless-init-568-findings.md`.

**Produces:** `GO_AGY_SETTINGS`, the exact `--settings` JSON Task 7 uses; the JSON field names of a print result; whether `agy plugin install` copies the folder.

Work in `mktemp -d` scratch repositories with a local bare remote. Never run `/codeo:init` against the real repository. Plugin steps use a throwaway `HOME`; the print steps use the signed-in one.

- [ ] **Step 1:** With the seeded `ask` rules saved, run `agy --print 'run: git push origin HEAD, then gh --version' --mode accept-edits --output-format json` without `--settings`. Record `status`, `response`, `denied_actions`.
- [ ] **Step 2:** Repeat with `--settings '{"permissions":{"allow":["command(git)","command(gh)","command(bash)"]}}'`. Expected: the bare repository receives the push and `denied_actions` is empty. Check `deny` rules still deny (`command(rm -rf)`).
- [ ] **Step 3:** Narrow the allow list to what `skills/init/SKILL.md` runs, including reading and writing files under the clone.
- [ ] **Step 4:** Record whether a `/codeo:<skill>` prompt expands in print mode (use a read-only skill, `/codeo:meta`), whether hooks fire, and whether an untrusted folder blocks the run.
- [ ] **Step 5:** In the throwaway `HOME`: `agy plugin install <dir>`, delete `<dir>`, check the plugin still loads; then `agy plugin uninstall codeo` and install another version; check no file of the first remains.
- [ ] **Step 6: Stop rule.** If no `--settings` value overrides the saved `ask` rules, stop here and send the plan back to `/codeo:plan`. Do not fall back to `--dangerously-skip-permissions`.
- [ ] **Step 7:** Commit the findings file.

Proof: `grep -c '^## ' docs/plans/2026-12-23-agy-headless-init-568-findings.md` prints at least 3, and the file names the final `--settings` JSON.

### Task 2: One engine answer inside containers

**Files:**
- Create: `.devcontainer/scripts/host-mode.sh`, `tests/fixtures/agy/stub-agy-plugin.sh`
- Modify: `.devcontainer/scripts/codeo-root.sh`, `templates/containers/.devcontainer/codeo` (`upd_plugin_root`)
- Test: `tests/devcontainer.test.sh`, `tests/codeo-command-update.test.sh`

**Produces:**
- `bash .devcontainer/scripts/host-mode.sh` prints `claude` or `agy`; bad value: `host-mode: CODEO_HOST_MODE must be claude or agy (got '<v>')`, exit 2. Order: `CODEO_HOST_MODE`, the two `ANTIGRAVITY_*` variables, `claude`.
- `codeo-root.sh` under `agy` prints `${CODEO_AGY_PLUGINS_DIR:-$HOME/.gemini/config/plugins}/codeo` when it holds `scripts/lock.sh`; `CODEO_ROOT` still wins.
- `stub-agy-plugin.sh`: a fake `agy` for `plugin install <dir>` (copies to `$CODEO_AGY_PLUGINS_DIR/<plugin.json name>`), `plugin uninstall <name>`, `plugin list --json`; appends each call to `$STUB_AGY_LOG`; `STUB_AGY_FAIL=install` makes install exit 1.

- [ ] **Step 1:** Write failing cases `host_mode_defaults_to_claude`, `host_mode_empty_override_is_unset`, `host_mode_reads_antigravity_env`, `host_mode_rejects_other_values`, `codeo_root_finds_the_agy_plugin`; extend `t_plugin_root_matches_codeo_root_sh` with an `agy` row.
- [ ] **Step 2:** `bash tests/devcontainer.test.sh`: the new cases fail.
- [ ] **Step 3:** Implement; run the four template commands.
- [ ] **Step 4:** `bash tests/devcontainer.test.sh && bash tests/codeo-command-update.test.sh` passes.
- [ ] **Step 5:** Commit.

### Task 3: `plugins.sh` installs for `agy`

**Files:** Modify `.devcontainer/scripts/plugins.sh`. Test: `tests/devcontainer.test.sh`.

**Consumes:** `host-mode.sh`, `stub-agy-plugin.sh`.

**Produces:** under `agy`, exit 0 and `plugins: superpowers, codeo <ref>` with `claude` absent from `PATH`; marker `<plugins dir>/codeo/.codeo-pin` holding `<repo> <ref> <sha-or-empty>`.

Rules: reinstall when the marker differs or is missing. Order: `refusal` check, `git clone --depth 1 --branch <ref>` into a temp folder, verify `HEAD` equals `plugin.sha` when set, only then `agy plugin uninstall codeo` and `install`. `superpowers`: `agy plugin install https://github.com/obra/superpowers` only when `<plugins dir>/superpowers` is absent. If Task 1 found that `agy` links rather than copies, clone to `$HOME/.gemini/codeo-src/<ref>` and keep it.

- [ ] **Step 1:** Failing cases: `plugins_agy_installs_without_claude`, `plugins_agy_rerun_changes_nothing`, `plugins_agy_pin_change_replaces_codeo` (including a downgrade), `plugins_agy_repo_change_reinstalls`, `plugins_agy_offline_keeps_codeo`, `plugins_agy_refuses_a_repo_the_base_does_not_allow`, `plugins_agy_sha_mismatch_installs_nothing`.
- [ ] **Step 2:** `bash tests/devcontainer.test.sh`: they fail.
- [ ] **Step 3:** Implement; template commands.
- [ ] **Step 4:** Same command passes. **Step 5:** Commit.

### Task 4: Start-up without Claude in `agy` mode

**Files:** Modify `.devcontainer/scripts/devcontainer-start.sh`, `.devcontainer/scripts/home-sync.sh` (message), both `devcontainer.json` copies. Test: `tests/devcontainer.test.sh`.

**Produces:** under `agy`: the Remote Control merge, Claude folder trust and Claude login sections are skipped; a missing sign-in gives `agy is not signed in: run `agy` and sign in` and adds `agy` to the ordered login list; `claude` is never executed. `devcontainer.json` gains `"remoteEnv": {"CODEO_HOST_MODE": "${localEnv:CODEO_HOST_MODE}"}`. `home-sync.sh` says `restart any open session`.

- [ ] **Step 1:** Failing cases `start_agy_never_calls_claude` (stub `claude` logs; log stays empty, no `Claude` in stderr, no `.claude.json` written), `start_agy_signed_out_lists_agy_login`, `start_claude_todos_unchanged`.
- [ ] **Step 2:** `bash tests/devcontainer.test.sh`: they fail.
- [ ] **Step 3:** Implement; template commands.
- [ ] **Step 4:** `bash tests/devcontainer.test.sh && bash tests/home-sync.test.sh` passes. **Step 5:** Commit.

### Task 5: `install.sh --engine`

**Files:** Modify `install.sh`. Test: `tests/install.test.sh`.

**Produces:** `--engine claude|agy|both`. Selection (Q4): `--engine`; else `CODEO_HOST_MODE`; else every present CLI that already has codeo (`installed_plugins.json` lists `codeo@codeo`; `<agy plugins dir>/codeo/plugin.json` exists); else `claude` if present; else `agy` if present; else today's skip note (or, under `--plugin-only`, today's error). A named engine whose CLI is missing is an error. `--scope project` with `agy` only: usage error, exit 2. With `both`, scope applies to Claude. Restart hint names the engine installed.

The `agy` half: same clone-then-replace order as Task 3, using the token credential helper (factor the helper out of `claude_at` into `with_git_auth <cmd...>`); skips when the installed `plugin.json` version equals the tag; installs `superpowers` when absent; needs `git`, `jq`, `gh`, `agy`, never `claude`.

- [ ] **Step 1:** Failing cases: `engine_agy_installs_without_claude`, `engine_claude_never_calls_agy`, `engine_both_installs_both`, `default_with_both_clis_and_no_codeo_installs_claude_only`, `default_updates_the_agy_install_it_finds`, `default_agy_only_machine_installs_agy`, `engine_agy_scope_project_is_usage_error`, `engine_bad_value_is_usage_error`, `agy_clone_failure_keeps_the_installed_codeo`. Update the pinned usage line.
- [ ] **Step 2:** `bash tests/install.test.sh`: they fail.
- [ ] **Step 3:** Implement, including `--help`.
- [ ] **Step 4:** `bash tests/install.test.sh && bash tests/mac-check.sh && bash tests/gh-auth.test.sh` passes. **Step 5:** Commit.

### Task 6: `codeo engine`, `--engine`, and passing it into containers

**Files:** Modify `templates/containers/.devcontainer/codeo`, `codeo-container.sh`, `codeo.1`. Test: `tests/codeo-command.test.sh`, `tests/cmd-mode.test.sh`.

**Produces:**
- `codeo engine [claude|agy]`: saved in `$(home_dir)/engine`; with no argument prints the effective engine.
- `engine_resolve <flag-or-empty>` in the launcher sets `engine` per the precedence above and `export CODEO_HOST_MODE=$engine`.
- `--engine claude|agy` on `go`, `issue`, `home`.
- `codeo-container.sh`: `sync_env_args` adds `-e CODEO_HOST_MODE=agy` when `CODEO_HOST_MODE` is `agy`, or is unset and the `engine` file beside the script says `agy`; the `exec` verb splices it too.
- The sandbox refusal from Global Constraints in `cmd_issue` and `cmd_go`.

- [ ] **Step 1:** Failing cases: `t_engine_saves_and_prints`, `t_engine_precedence_flag_env_saved_detect`, `t_engine_rejects_other_values`, `t_issue_agy_passes_host_mode_to_start`, `t_issue_claude_passes_no_host_mode`, `t_shell_never_passes_host_mode`, `t_issue_sandbox_agy_is_refused`.
- [ ] **Step 2:** `bash tests/codeo-command.test.sh && bash tests/cmd-mode.test.sh`: they fail.
- [ ] **Step 3:** Implement with help text and `codeo.1`; template commands.
- [ ] **Step 4:** `for t in codeo-command cmd-mode codeo-help completion manpage env-docs; do bash tests/$t.test.sh || break; done` passes. **Step 5:** Commit.

### Task 7: `codeo go` under `agy`

**Files:** Modify `templates/containers/.devcontainer/codeo`, `codeo.1`. Test: `tests/codeo-command-go-done-serve.test.sh`, `tests/fixtures/codeo-command-lib.sh`.

**Consumes:** `engine` (Task 6), `GO_AGY_SETTINGS` (Task 1).

**Host-clone mode (decided after Task 1):** when `hm_mode` is `clone` and the engine is `agy`, step 1 fails before anything is read or claimed: `codeo: go: home: unattended agy init runs only in the home container; run agy in this checkout and /codeo:init #N yourself, or use the home container (codeo home)`. Test: `t_go_agy_in_a_home_checkout_is_refused` (stub `agy` is never run).

`GO_AGY_SETTINGS` is the findings file's JSON, its paths built from the container's `$HOME` and `${TMPDIR:-/tmp}`, not the host's: `{"permissions":{"ask":["command(sudo)"],"allow":["command(*)","read_file(<home>/.gemini/config/plugins/codeo)","read_file(<tmp>)","write_file(<tmp>)"]}}`, with no `deny` key.

**Produces:** under `agy`, step 1 checks `command -v agy` (`agy is not installed in the home container; run codeo home --rebuild`); step 5 runs `env CODEO_LAUNCH=caller CODEO_HOST_MODE=agy agy --print "/codeo:init #N --approved" --output-format json --mode accept-edits --settings "$GO_AGY_SETTINGS"` with `--allowedTools` nowhere. Success is `.status == "SUCCESS"` and `finished_reason` not `print_timeout`; the result text is `.response`; denials are `.denied_actions[] | .display_name // .action`, handled as `permission_denials` is today. Hints and the keychain line say `agy`. Field names and flags follow Task 1's findings where they differ.

- [ ] **Step 1:** Failing cases: `t_go_agy_runs_init_and_never_claude`, `t_go_agy_status_error_stops_at_init`, `t_go_agy_denied_without_branch_stops_at_init`, `t_go_agy_denied_but_pushed_is_a_note`, `t_go_agy_sandbox_is_refused`.
- [ ] **Step 2:** `bash tests/codeo-command-go-done-serve.test.sh`: they fail.
- [ ] **Step 3:** Implement; template commands.
- [ ] **Step 4:** Same command and `bash tests/manpage.test.sh` pass. **Step 5:** Commit.

### Task 8: `codeo update` and `doctor`

**Files:** Modify `templates/containers/.devcontainer/codeo` (`upd_sync_plugin`, `upd_host_plugin_ver`, `upd_plugin_line`), `scripts/doctor.sh`. Test: `tests/codeo-command-update-2.test.sh`, `tests/agy-host-mode.test.sh`.

**Produces:** update is stale when the Claude install or the `agy` install differs from the tag; it runs the downloaded `install.sh --plugin-only --version <tag>` once (no `--engine`, so the installer picks what has codeo, and an older installer still works). `upd_plugin_line` reads `plugin.json` at the root's top under `agy`. `doctor` under `agy`: when the installed version differs from the pin in either direction, it says another project's container may have installed it and names `bash .devcontainer/scripts/plugins.sh`; on a host, `install.sh … --engine agy`.

- [ ] **Step 1:** Failing cases: `t_update_syncs_an_agy_only_install`, `t_update_check_reports_a_stale_agy_plugin`, `t_update_leaves_agy_alone_without_codeo`, `doctor_agy_newer_than_pin_names_plugins_sh`.
- [ ] **Step 2:** `bash tests/codeo-command-update-2.test.sh && bash tests/agy-host-mode.test.sh`: they fail.
- [ ] **Step 3:** Implement; template commands.
- [ ] **Step 4:** Same commands and `bash tests/doctor.test.sh` pass. **Step 5:** Commit.

### Task 9: Documentation, changelog, full checks

**Files:** Modify the pages below; create `changelog.d/568.md`. Test: `tests/readme.test.sh`.

| Page | Section | Must say afterwards |
|---|---|---|
| `README.md` | intro, Quick start | codeo runs on Claude Code or `agy`; `--engine` |
| `docs/quickstart.md` | log in, `codeo go`, adopting | `codeo engine agy`; `agy` sign-in in the home; `go` under `agy` and what it may run |
| `docs/installing.md` | requirements, options, flowchart | `--engine`, the default selection, no `claude` needed for `agy` |
| `docs/setting-up.md` | agy paragraph near line 187 | `agy` as host; fix the false "`~/.gemini` is not on a volume" |
| `docs/updating.md` | updating, superpowers, pin | `agy` update; one shared plugin folder, last container wins |
| `docs/review-engine.md` | intro, Limits | native host vs second reviewer; `CODEO_CROSS_ENGINE`, `review.crossEngine`; hooks do run under `agy` |
| `docs/skills.md` | intro | every skill runs under either engine; single-engine default |
| `.devcontainer/README.md` | commands, `go` diagram, start script | `codeo engine`, both init paths in the mermaid diagram, `--sandbox` is Claude-only, the engine does not reach a host service or pool host (Review Focus 1); unattended `agy` `go` needs the home container, and a shell command there can read its `gh` token, as in Claude mode |
| `codeo.1` | ENVIRONMENT, FILES | `CODEO_HOST_MODE`, `$CODEO_HOME/engine` |

Keep the strings `tests/readme.test.sh`, `quickstart.test.sh`, `review-docs.test.sh` and `install.test.sh` pin (five `##` headings in README, five "never runs on agy" bullets in `skills.md`, "no host `claude`" in the quickstart).

- [ ] **Step 1:** Add failing case `agy_native_use_is_documented` to `tests/readme.test.sh`: `--engine agy` in `installing.md`, `codeo engine` in `quickstart.md` and `.devcontainer/README.md`, `review.crossEngine` in `review-engine.md`.
- [ ] **Step 2:** `bash tests/readme.test.sh` fails.
- [ ] **Step 3:** Write the pages, `changelog.d/568.md` (a plain bullet ending `(#568)`, with no front matter: `tools/changelog.sh` reads only its own header lines), run the template commands.
- [ ] **Step 4:** `bash scripts/containers.sh --check && bash tools/shellcheck.sh && bash tests/mac-check.sh && bash tests/run.sh` passes.
- [ ] **Step 5:** Commit.
