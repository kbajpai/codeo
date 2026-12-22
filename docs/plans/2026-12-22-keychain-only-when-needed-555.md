# Require the Unlocked macOS Login Keychain Only When Host Keychain Access Is Needed Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** On a macOS host with a locked `login.keychain-db`, `codeo done <N>` never stops on the keychain, and `codeo go <N>` stops on it only when something `go` runs on this host reads it (host `claude` in clone mode, `sbx` for a sandbox, or host `docker` building the container here with a credential helper that is the macOS keychain), naming that program.

**Architecture:** `keychain_check` (one unconditional call at the top of `cmd_go` and `cmd_done`) is replaced by three small functions in `templates/containers/.devcontainer/codeo`: `keychain_locked` (the `security` probe, unchanged), `keychain_refuse <who>` (the one refusal line) and `go_keychain_gate` (the decision), called by `cmd_go` once, right after `home_pick` and before `home_sync_entry`. `cmd_done` loses its call. The decision is made only when the keychain is locked, so an unlocked keychain costs nothing extra.

**Tech Stack:** bash (the `codeo` host command, runs on macOS bash 3.2-compatible code paths only where it already did), `jq`, the stubbed host in `tests/fixtures/codeo-command-lib.sh`, `bash tests/run.sh`, `tools/man-embed.sh`, `scripts/containers.sh`, `tools/shellcheck.sh`.

**Spec:** `.codeo/555/init.md` (`## Outcome`: the five acceptance criteria); `.codeo/555/plan.md` Q1-Q6 with their answers and its Notes; `docs/plans/2026-12-13-docker-cli-plugins-serve-check-381.md` for why a Docker config with no `credsStore`, `credHelpers` or non-empty `auths` falls back to `docker-credential-osxkeychain`.

## Decisions

```mermaid
flowchart TD
    A["codeo go N (after need_not_worker, args ok)"] --> P["home_pick"]
    P -- none --> PE["stop: go: home: ..."]
    P -- "clone | container" --> L{"keychain_locked?<br/>(macOS, security, file; one security call)"}
    L -- "no / not macOS" --> GO["go on: home_sync_entry, ..."]
    L -- yes --> M{"hm_mode"}
    M -- clone --> R1["refuse: claude on this host reads it"]
    M -- container --> S{"kind = sandbox?<br/>(--sandbox or saved default)"}
    S -- yes --> R2["refuse: sbx reads it"]
    S -- no --> V{"home-launch.sh ping, run in the home:<br/>exit 3 or 127 = starts here"}
    V -- "a service answers (pool, host service)" --> GO
    V -- "starts on this machine" --> D{"Docker config reaches the keychain?"}
    D -- no --> GO
    D -- "yes (or jq cannot tell)" --> R3["refuse: docker on this host reads it"]
```

`codeo done N` has no keychain step in either mode (Q1): its `git fetch`, `cleanup.sh prove`, `codeo rm` and `intake.sh commit` run no `claude` and pull no image. A `gh` or `git` that cannot read a credential stops it at `prove` with that tool's first line, before anything is removed.

**Docker config reaches the keychain** (Q2, with the engineer's two edge cases): read `${DOCKER_CONFIG:-$HOME/.docker}/config.json`. It does when the file is missing; or `jq` cannot read it, it is not a JSON object, or `credsStore` is present and not a string; or `credsStore` or any `credHelpers` value is `desktop` or `osxkeychain`; or `credsStore` is unset or `""`, `credHelpers` is empty, and `auths` is not an object holding at least one entry (the fallback to `docker-credential-osxkeychain` that #381 documented; `"auths": {}` counts as absent). Any other helper (`pass`, `ecr-login`, ...) and a non-empty `auths` do not. Without `jq` the function stops with the existing `jq is not installed` message before it reads the file. The check is `jq -e` with this filter, which exits 0 when the keychain is reachable, 1 when it is not, and anything else (bad JSON) means reachable:

```jq
def osx: . == "desktop" or . == "osxkeychain";
def obj: if type == "object" then . else {} end;
if type != "object" then true
elif ((.credsStore // "") | type) != "string" then true
else
  (.credsStore // "") as $store
  | (.credHelpers | obj) as $helpers
  | (.auths | obj) as $auths
  | ($store | osx)
    or ($helpers | to_entries | any(.value | osx))
    or ($store == "" and ($helpers | length) == 0 and ($auths | length) == 0)
end
```

**Starts here** is `home-launch.sh ping` exiting 3 (no service is configured, or none answers) or 127 (the script is not in the home), run through `home_exec` in the home. Exit 0 (a host answered) or exit 1 (the request is refused, so `container` fails by itself with its own reason) is not "starts here". That is the same split `go_start_container` uses to decide whether it falls back to `codeo issue` on this machine.

**The refusal line** keeps its opening and its unlock command and names only what applies:

```
codeo: the login keychain is locked, and <who> reads it; unlock it, then run this again: security -v unlock-keychain ~/Library/Keychains/login.keychain-db
```

`<who>` is `claude on this host` (clone mode, checked first, so `CODEO_HOME_CLONE` with `--sandbox` also says `claude on this host`), `sbx` (a sandbox start, Q3), or `docker on this host` (a container started here). It is printed with `die`, so it still reads `codeo: the login keychain is locked, ...` and exits 1.

**The kind** (`--container`, `--sandbox`, else the saved default) is resolved once, right after the arguments, into `kind`; step 7 reuses it instead of resolving again.

**Step list.** The docs and help say `go` has eight steps starting with `keychain`; the progress output already numbers seven (`[1/7] home`). After this change `keychain` is no longer a step of its own: the lists name the seven that are numbered, and the keychain refusal is part of `home`.

## Global Constraints

- **Invariants.** No invariants document is configured (`.invariants` is absent), so there is none to check against.
- **Gate and scope.** Q5 and Q6, both *proceed and coordinate*: #554 (`qc`, back to `/codeo:implement`) edits other passages of `docs/troubleshooting.md` and `docs/setting-up.md` and has its own `changelog.d/554.md`; #556 (`init`, no footprint pushed) will, per the engineer, also edit `templates/containers/.devcontainer/codeo`, `templates/containers/.devcontainer/codeo.1`, `docs/troubleshooting.md`, `.devcontainer/README.md` and `tests/codeo-command-go-done-serve.test.sh`. `.devcontainer/codeo`, `.devcontainer/codeo.1`, `tools/man-embed.sh`'s embedded block and every `codeo-template: N` stamp are generated: whichever branch merges second does not hand-merge them but resolves the template files, then re-runs Task 3's commands. Edit only the passages named below.
- **Where the tests run.** `tests/fixtures/codeo-command-lib.sh` runs `.devcontainer/codeo`, the rendered copy, not the template. Every task that edits the template ends with `bash scripts/containers.sh --force` before its proof.
- **No shared environment** is configured, so no task carries `Needs lease:`, and every task runs in this checkout. No task runs on the engineer's host (Q4: stubs and CI only); the live behaviour on a real Mac is not verified here, and the README says so.
- **Documentation moved.** Pages: `.devcontainer/README.md` (the `codeo go`/`codeo done` section, its flowchart, and *The keychain over SSH on macOS*), `docs/setting-up.md` (the `codeo go`/`codeo done` paragraph), `docs/troubleshooting.md` (one new entry), the `codeo go` and `codeo done` help text and `codeo.1` page, and the new `changelog.d/555.md`. No wiki module. `docs/quickstart.md` and `docs/home-checkout.md` talk about `codeo home` and are unchanged.
- **Out of scope** (the issue): changing keychain settings or unlocking automatically; `gh` authentication on macOS.

## File Structure

- Modify `templates/containers/.devcontainer/codeo`: replace `keychain_check`; `cmd_go`, `cmd_done`; the `go` and `done` help text.
- Modify `templates/containers/.devcontainer/codeo.1`; re-generated: `.devcontainer/codeo`, `.devcontainer/codeo.1` (and the stamp lines, by `scripts/containers.sh`).
- Modify `tests/fixtures/codeo-command-lib.sh` (pass `DOCKER_CONFIG` through `cm_run`; a ping stub), `tests/codeo-command-go-done-serve.test.sh`, `tests/codeo-command.test.sh`.
- Modify `.devcontainer/README.md`, `docs/setting-up.md`, `docs/troubleshooting.md`; create `changelog.d/555.md`.

---

### Task 1: `codeo done` has no keychain check

**Files:** Modify `templates/containers/.devcontainer/codeo` (`cmd_done`), `tests/codeo-command-go-done-serve.test.sh`, `tests/codeo-command.test.sh`.

- [ ] **Step 1: Write the failing tests.** In `tests/codeo-command-go-done-serve.test.sh` add, and list in the final `cases=( ... )` array:
  - `t_done_locked_keychain_in_container_mode_goes_on`: `done_container_setup "$current"`, `cm_keychain`, `echo Darwin >"$cm_dir/uname_out"`, `echo 36 >"$cm_dir/security_status"`, run `done 5` as `t_done_stopped_home_is_started_by_exec` does. Expect exit 0, no `keychain is locked` in stderr, `cleanup.sh prove 5` in the calls, and **no** `security` line in `$cm_dir/calls`.
  - `t_done_locked_keychain_in_clone_mode_goes_on`: the same with `cm_cwd="$cm_dir/clone"` (home checkout as the home) and `done 5 --sandbox`, as `t_done_uses_the_current_directory_without_a_container` runs it.
  In `tests/codeo-command.test.sh` the three cases that reach the keychain through `done 5` (`t_keychain_locked_stops_before_any_call`, `t_keychain_unlocked_goes_on`, `t_keychain_missing_file_goes_on`) stop being about `done`. Rewrite them in Task 2 (they need `go` and a home-role clone); in this task only change `t_keychain_unlocked_goes_on` and `t_keychain_missing_file_goes_on` to run `go 5` instead of `done 5`, with `cm_clone "$cm_dir/clone" stray` as they have it (a `stray` clone stops `go` at `home` with `is not a codeo home checkout`, before any keychain call), and leave `t_keychain_locked_stops_before_any_call` for Task 2.
- [ ] **Step 2: Run them to see the failure.** `bash tests/codeo-command-go-done-serve.test.sh` — expected: the two new cases FAIL (`done` stops with `codeo: the login keychain is locked, ...`).
- [ ] **Step 3: Implement.** In `cmd_done` delete the line `keychain_check` (the call, not yet the function). Run `bash scripts/containers.sh --force` to render `.devcontainer/codeo`.
- [ ] **Step 4: Proof of done.** `bash tests/codeo-command-go-done-serve.test.sh` must print `all cases passed` and exit 0; the `t_keychain_unlocked_goes_on` change in `tests/codeo-command.test.sh` must hold: `bash tests/codeo-command.test.sh` prints `all cases passed` except it still fails `t_keychain_locked_stops_before_any_call` until Task 2, which is the only allowed failure here.

### Task 2: `codeo go` decides after `home_pick`

**Files:** Modify `templates/containers/.devcontainer/codeo` (`keychain_check` → three functions, `cmd_go`), `tests/fixtures/codeo-command-lib.sh`, `tests/codeo-command-go-done-serve.test.sh`, `tests/codeo-command.test.sh`.

- [ ] **Step 1: Fixture changes.** In `cm_run` (`tests/fixtures/codeo-command-lib.sh:196-201`) pass `${DOCKER_CONFIG:+DOCKER_CONFIG="$DOCKER_CONFIG"}` through `env -i`. In `go_setup`'s `home-launch.sh` stub, make `ping` log like any verb and exit `$d/ping_rc` when that file exists, else 0 (the existing `hl_rc` still governs `start`). A helper `go_docker_config <json>` writes the JSON to `$cm_dir/h/.docker/config.json` (creating the directory). A helper `go_locked` does `cm_keychain`, `echo Darwin >"$cm_dir/uname_out"`, `echo 36 >"$cm_dir/security_status"`.
- [ ] **Step 2: Write the failing tests** (all in `tests/codeo-command-go-done-serve.test.sh`, each listed in `cases=( ... )`). Every refusal case expects exit 1, stderr exactly the line from *Decisions* with the stated `<who>`, and that no `board.sh`, `claude`, `intake.sh` or `home-launch.sh start` call was made:
  - `t_go_keychain_locked_clone_mode_refuses_naming_claude` — this is the existing `t_go_keychain_locked_makes_no_other_call`, renamed and its expectation changed to `claude on this host`; its calls are exactly one line (`security ...`) as before. Delete the old name from the array.
  - `t_go_keychain_locked_clone_mode_with_sandbox_still_names_claude` — `go 5 --sandbox` in clone mode.
  - `t_go_keychain_locked_container_sandbox_refuses_naming_sbx` — `go_container_setup`, `go_locked`, `go 5 --sandbox`, and again with `echo sandbox >"$cm_home/default"` and no flag. The calls hold no `home-launch.sh ping`.
  - `t_go_keychain_locked_container_service_answers_goes_on` — `go_container_setup`, `go_locked`, `ping_rc` absent (0), a Docker config that *does* reach the keychain (`{}`): `go 5` exits 0, the calls hold `home-launch.sh ping` before `home-launch.sh start 5 feat/5-x`, and stdout is the usual three lines.
  - `t_go_keychain_locked_container_local_start_refuses_naming_docker` — `ping_rc` = 3, then again with 127, each with the configs `{}` (also: no file at all), `{"auths":{}}`, `{"credsStore":""}`, `{"credsStore":"desktop"}`, `{"credsStore":"osxkeychain","auths":{"a":{}}}`, `{"credHelpers":{"x.io":"desktop"},"auths":{"a":{}}}`, `[]`, `not json`, `{"credsStore":5,"auths":{"a":{}}}`. Each refuses with `docker on this host`, and the calls hold the `ping` and no `start`.
  - `t_go_keychain_locked_container_local_start_with_a_credential_free_config_goes_on` — `ping_rc` = 3 with `{"auths":{"codeo.invalid":{}}}`, `{"credsStore":"pass"}`, `{"credHelpers":{"x.io":"ecr-login"}}`: `go 5` does not refuse and reaches the `container` step (it runs `codeo-container.sh issue 5 feat/5-x` on this machine as `t_go_prints_the_resolved_name`'s neighbours expect).
  - `t_go_keychain_locked_container_honours_docker_config_env` — `DOCKER_CONFIG="$cm_dir/dc"` with a credential-free `config.json` there and `{}` in `$HOME/.docker`: goes on; and the reverse: refuses.
  - `t_go_keychain_locked_container_without_jq_stops_on_jq` — `rm -f "$cm_dir/bin/jq" "$cm_dir/sys/jq"` or however the existing jq-missing case removes it (copy that case's mechanism), `ping_rc` = 3: stderr holds `codeo: go: home: jq is not installed`, and no read of the config is observable (the config is unreadable JSON, so a read would have refused with `docker on this host` instead).
  - `t_go_keychain_unlocked_makes_no_extra_call` — `go_container_setup`, `cm_keychain`, Darwin, security status 0: the calls hold one `security` line and no `home-launch.sh ping`.
  - `t_go_keychain_check_follows_home_pick` — Darwin, locked, `: >"$cm_dir/psnames"` and a `cm_cwd` that is not a home: stderr is `codeo: go: home: no home container and no home checkout: ...`, not the keychain line (`home_pick` runs first, so a missing home is reported before the keychain).
  In `tests/codeo-command.test.sh` rewrite `t_keychain_locked_stops_before_any_call` to run `go 5` with `CODEO_HOME_CLONE` naming a clone whose `role.sh` answers `home` (copy how `done_setup` in the go-done-serve file builds it, or move the three keychain cases into the go-done-serve file and delete them here and from the `cases` array, and say so in the commit message): expect the `claude on this host` line and that the calls are exactly the one `security` line.
- [ ] **Step 3: Run them to see the failure.** `bash tests/codeo-command-go-done-serve.test.sh` and `bash tests/codeo-command.test.sh` — expected: the new `go` cases FAIL (the old unconditional check refuses with `claude and docker read it`, or does not run `ping`).
- [ ] **Step 4: Implement** in `templates/containers/.devcontainer/codeo`:
  - Replace `keychain_check` and its comment with `keychain_locked`, `keychain_refuse`, `docker_reaches_keychain` (the `jq` filter above; stops with `go_fail home "jq is not installed"` when `jq` is missing; reads `${DOCKER_CONFIG:-$HOME/.docker}/config.json`; returns 0 when reachable: a missing file, or `jq -e` exit other than 1), `go_starts_here` (runs `home_exec bash .devcontainer/scripts/home-launch.sh ping >/dev/null 2>&1`; succeeds on status 3 or 127) and `go_keychain_gate` as in *Decisions*. Each has a comment saying what it returns, in the file's style.
  - In `cmd_go`: after the argument loop and `need_not_worker go`, resolve `kind` (the three lines now at step 7: `kind=$kind_flag`; `[[ -n "$kind" ]] || kind=$(saved_default)`; `[[ "$kind" == sandbox ]] || kind=container`) and delete them from step 7; delete the `keychain_check` line; after `home_pick || go_fail home "${hm_err}"` and `prog_spin_stop`, call `go_keychain_gate` before `home_sync_entry`.
  - `docker` in `ensure_home`/`home_exec` is the home container's own, started with `docker start`/`exec`, which read no credential; do not gate them.
  Then `bash scripts/containers.sh --force`.
- [ ] **Step 5: Proof of done.** `bash tests/codeo-command-go-done-serve.test.sh` and `bash tests/codeo-command.test.sh` each print `all cases passed` and exit 0; `bash tools/shellcheck.sh` exits 0.

### Task 3: Help text, man page, re-stamp, re-render

**Files:** Modify `templates/containers/.devcontainer/codeo` (the `go` and `done` help text, and the lines it embeds), `templates/containers/.devcontainer/codeo.1`; regenerate `.devcontainer/codeo`, `.devcontainer/codeo.1`.

- [ ] **Step 1: Write the failing test.** In `tests/codeo-command-go-done-serve.test.sh` add `t_go_help_lists_seven_steps_and_the_keychain_rule`: `cm_setup "$current"`, `cm_run go --help`, expect exit 0 and stdout holding `home, branch, board, leases, init, verify, container` and no `keychain, home`, and holding `login keychain` once; `cm_run done --help` holds `needs no keychain` (the exact words you write in Step 3). Add the case to `cases=( ... )`.
- [ ] **Step 2: Run it.** `bash tests/codeo-command-go-done-serve.test.sh` — expected: `t_go_help_lists_seven_steps_and_the_keychain_rule` FAILS (the help still lists `keychain, home`).
- [ ] **Step 3: Edit.** In the `go` help text (line ~1039) and `codeo.1` (line 98): "Take issue N through its steps: home, branch, board, leases, init, verify, container." and add one sentence after the home paragraph: on macOS, a locked login keychain stops `go` at the home step only when this host's `claude` (a home checkout), `sbx` (a sandbox) or `docker` (a container started on this machine, with a Docker credential helper that is the macOS keychain) needs it, and the line names which. In the `done` help text and its `codeo.1` entry add: "`done` needs no unlocked keychain." (the exact words the test expects). Keep the file's line style (the man page is one sentence per line).
- [ ] **Step 4: Regenerate.** `bash tools/man-embed.sh`, then `bash scripts/containers.sh --stamp`, then `bash scripts/containers.sh --force`.
- [ ] **Step 5: Proof of done.** `bash tests/codeo-command-go-done-serve.test.sh` prints `all cases passed`; `bash tools/man-embed.sh --check` exits 0; `bash scripts/containers.sh --check` exits 0 and prints no `older`, `newer` or `edited` line.

### Task 4: Documentation and the changelog fragment

**Files:** Modify `.devcontainer/README.md`, `docs/setting-up.md`, `docs/troubleshooting.md`; create `changelog.d/555.md`. Documentation-only task: its proof is the documentation tests and a link check named in Step 5.

- [ ] **Step 1: `.devcontainer/README.md`, section *Starting and finishing an issue with one command*.**
  - Replace "On macOS both run the keychain check first (see *The keychain over SSH on macOS*)." with: on macOS `go` checks the login keychain after it picks the home, and only a locked keychain that something `go` runs needs stops it; `done` never checks it (see *The keychain over SSH on macOS*). Change "A worker refuses `codeo home`, `go` and `done` with … before the keychain check" to "… before the home is picked".
  - The flowchart: remove node `K`/`KE` between `B` and `H`; after `H -- found` add the decision nodes of *Decisions* above (locked? → mode → sandbox → ping → Docker config → refuse or continue), with the refusal nodes stating `<who>`. Keep it valid Mermaid (the existing blocks are the style).
  - "`codeo go` has eight steps, in this order: `keychain`, `home`, ..." becomes "seven steps ... `home`, `branch`, `board`, `leases`, `init`, `verify` and `container`", and "Each failure after the keychain check starts with one line" becomes "Each step failure starts with one line"; the parenthetical keeps saying a locked keychain prints the keychain section's own `codeo: the login keychain is locked` line, now at the `home` step.
  - After the `codeo done <N>` paragraph's first sentence add: it has no keychain check; with `CODEO_HOME_CLONE` the `git` and `gh` it runs on the host read whatever credentials the engineer keeps (`gh auth login --insecure-storage` keeps `gh`'s out of the keychain) and a failure stops it at `prove` with that tool's line, before anything is removed.
- [ ] **Step 2: `.devcontainer/README.md`, section *The keychain over SSH on macOS*.** Replace "`codeo go` and `codeo done` run `security show-keychain-info ...` first, so a locked keychain stops them before any `git`, `gh`, `docker`, `claude` or `curl` call ..." with the new rule, keeping the words `security show-keychain-info` and the unlock command (`tests/readme.test.sh` pins both): `go` runs `security show-keychain-info ~/Library/Keychains/login.keychain-db` after it picks the home; unlocked costs nothing more; locked, it stops in three cases and names the program, `claude on this host` (a home checkout, `CODEO_HOME_CLONE`), `sbx` (a sandbox start), `docker on this host` (a container started on this machine whose Docker config reaches the keychain: the config file is missing or unreadable, names `desktop` or `osxkeychain` as `credsStore` or in `credHelpers`, or has no `credsStore`, no `credHelpers` and no non-empty `auths`; `DOCKER_CONFIG` selects the file). A start through the host service or a pool host (`home-launch.sh ping` answers) never stops it, because that start runs under `sshd` with the credential-free `docker-config/config.json`. `done` never stops. Say what is not verified on a real Mac: that a locked keychain no longer stops `done` or a service-started `go`, and whether `sbx` really needs it to start a sandbox, are checked with stubs and CI only. Say how to avoid the unlock: `codeo serve install` (credential-free config), or `DOCKER_CONFIG` pointing at a config with a non-empty `auths` and no helper.
- [ ] **Step 3: `docs/setting-up.md` (the paragraph beginning "On the host the command also starts and finishes an issue in one step").** Replace "and on macOS they stop first on a locked login keychain" with: on macOS `codeo go` stops on a locked login keychain only when a program it runs on this host needs it (and names it), and `codeo done` does not check it. Add the `#the-keychain-over-ssh-on-macos` link.
- [ ] **Step 4: `docs/troubleshooting.md`.** Add one entry after the one for the worker refusal (the one whose cause says "On macOS the refusal comes before the keychain check", which stays true), in the same `**Symptom.** / **Cause.** / **Fix.**` form: Symptom `codeo go <N>` prints `codeo: the login keychain is locked, and <claude on this host|sbx|docker on this host> reads it; ...`. Cause: the three cases and what each program is. Fix: unlock it with the command, or remove the need (a service or pool start, `codeo serve install`, a credential-free `DOCKER_CONFIG`, `gh auth login --insecure-storage`), and that `codeo done` is not affected. Link to the README section.
- [ ] **Step 5: Changelog.** Create `changelog.d/555.md`: three header lines `Config schema: 1 (unchanged)`, `Shared state: none`, `Safe to bump mid-workflow: yes`, a blank line, then one bullet: `codeo go` and `codeo done` no longer stop on a locked macOS login keychain when nothing they run on the host needs it: `done` never checks it; `go` checks only for host `claude` (a home checkout), `sbx` (a sandbox) and `docker` (a container started on this machine through a Docker config that reaches the keychain), and names the program; managed templates are re-stamped, so run `codeo update` / `scripts/containers.sh --force` (`#555`). Match the wording style of `git show origin/fix/554-skip-host-only-gate-probes:changelog.d/554.md`.
- [ ] **Step 6: Proof of done.** `bash tests/run.sh readme codeo-command` exits 0 (the README, the docs links and the command suites); `bash tools/changelog.sh cat | grep -c '#555'` prints `1`.

### Task 5: The whole suite

- [ ] **Step 1:** `bash tests/run.sh` exits 0 (the `shell` suite's own test command; it takes several minutes).
- [ ] **Step 2:** `bash tools/shellcheck.sh` exits 0, `bash tests/mac-check.sh` exits 0, `bash scripts/containers.sh --check` exits 0, `bash tools/man-embed.sh --check` exits 0.
- [ ] **Step 3:** `git status --short` lists only the files under *File Structure*; if the generated `.devcontainer/` copies differ from the templates, `bash scripts/containers.sh --force` and re-run Step 1.
- [ ] **Proof of done:** Steps 1 and 2 exit 0.
