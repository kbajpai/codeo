# Use `timeout`, then `gtimeout`, then no bound at the seven remaining timeout-guarded call sites — Implementation Plan (#367)

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** On a machine whose only timeout binary is Homebrew's `gtimeout`, every network or git call that codeo bounds with `timeout` today is bounded with `gtimeout`; with `timeout` on `PATH` nothing changes, and with neither each call still runs unbounded as it does today.

**Architecture:** #355 landed `codeo_timeout_bin` in `lib/env.sh` (`timeout`, else `gtimeout`, else nothing; always exit 0) and uses it in `review.sh` and `doctor.sh`'s `agy` check. Seven sites still test `command -v timeout` alone. Five of them live in the plugin and can reach `lib/env.sh`, so they take their binary from the helper. Three are standalone host scripts (`install.sh`, and the templates of `codeo` and `codeo-serve.sh`) that are downloaded or copied alone and cannot source `lib/`, so each carries the same two-step lookup inline, in a form bash 3.2 accepts.

```mermaid
flowchart TD
    H["codeo_timeout_bin (lib/env.sh)"] --> D1["doctor.sh plugin-allow: [bin 20] git ls-remote"]
    H --> D2["doctor.sh wiki: [bin 40] wiki.sh status"]
    H --> W["wiki.sh net_git: [bin net_limit] git …"]
    H --> L["live.sh bounded: [bin push_timeout] …"]
    H --> K["hooks/live-signal.sh: [bin 8] lock.sh take web"]
    I["inline lookup: timeout, else gtimeout, else none"] --> S["codeo-serve.sh git_t: [bin 60] git …"]
    I --> U["codeo upd_git: [bin 20] git …"]
    I --> N["install.sh remote_git: [bin 20] git …"]
```

**Tech Stack:** Bash (bash 3.2 and BSD tools for `codeo-serve.sh`, `codeo` and `install.sh`), the repository's `shell` suite, the fixtures `tests/fixtures/stub-timeout.sh` and `tests/fixtures/path-without.sh`, `scripts/containers.sh --stamp`, `shellcheck`.

**Spec:** none — the issue's Key Requirements fix the behaviour; the reasoning is in this header and `.codeo/367/plan.md`. The standing reference that names one of these bounds, `docs/handoff.md`, is updated by Task 5.

**Decisions.**

- **Reuse `codeo_timeout_bin` as it is.** The issue asks for "a small shared helper"; #355 already shipped it, so no new helper is written and `lib/env.sh` does not change.
- **The hook sources `lib/env.sh`,** only inside its no-lock branch (the only place that bounds anything), after the interval claim, so the common path of the hook costs nothing more. The issue names `hooks/live-signal.sh` among the helper's users. Rejected: an inline copy in the hook (a second list to keep equal inside the plugin, where the helper is one `source` away).
- **The standalone scripts carry the lookup inline,** one `local t` and an `if`/`elif`, identical in all three. Rejected: sourcing a shared file (`install.sh` is piped from `curl`, and `codeo` and `codeo-serve.sh` are installed alone); a bash watchdog as a third fallback (the issue asks for the existing unbounded fallback; `codeo-pool.sh` has its own and is not in scope).
- **Not changed:** `.devcontainer/scripts/plugins.sh` calls `timeout 20` unguarded, but it runs only inside the Linux container, and the issue rules out new bounds. `codeo-pool.sh` and `home-launch.sh` use their own `bounded` watchdog and never call `timeout`.

## Global Constraints

- **Invariants:** none configured for this project (`.invariants` is absent), so there is no document to check against.
- **The order, exactly:** `timeout` when it is on `PATH`, else `gtimeout`, else no bound. `timeout` wins when both exist.
- **The bounds keep their values:** doctor `plugin-allow` 20, doctor `wiki` 40, `net_git` `${net_limit:-60}`, `live.sh` `$push_timeout`, the hook 8, `git_t` 60, `upd_git` 20, `remote_git` 20. With `timeout` on `PATH` every command line is byte-for-byte what it is today.
- **Everything else about each call is unchanged:** `GIT_TERMINAL_PROMPT=0`, `</dev/null`, exit codes, messages, and how exit 124 is read.
- **`lib/env.sh` and `scripts/review.sh` do not change.**
- **bash 3.2 and BSD only** in `codeo-serve.sh`, `codeo` and `install.sh`: no arrays added, no `local -a`, no `${var,,}`; `tests/serve-portable.test.sh` and `tests/cmd-mode.test.sh` keep passing.
- **The inline lookup, exactly,** in each of the three standalone functions (`<n>` is 60, 20, 20; the prefix and redirect of each function stay as they are):

  ```bash
      local t=""
      if command -v timeout >/dev/null 2>&1; then t=timeout; elif command -v gtimeout >/dev/null 2>&1; then t=gtimeout; fi
  ```

  followed by the function's existing two branches, the bounded one calling `"$t" <n> git "$@"` when `t` is not empty.
- **Templates are the source.** `codeo` and `codeo-serve.sh` are edited under `templates/containers/.devcontainer/`, then `bash tools/man-embed.sh`, `bash scripts/containers.sh --stamp` and `bash scripts/containers.sh --force` give each its next revision, rewrite `templates/containers.manifest` and refresh this repository's copies under `.devcontainer/`. `SHA256SUMS` is written only by a release and is not touched.
- **Tests never need a real timeout binary.** Every new case hides `timeout` and `gtimeout` and, where it wants one, puts a logging stand-in on `PATH` under the name it needs, so the cases give the same result on Linux, stock macOS and macOS with coreutils. No test writes a system directory into a `PATH` (`tests/system-path.test.sh`).
- **Each new case is registered** where its file lists cases (the `for c in …` list, the `cases=( … )` array, or straight-line `case_desc=` blocks), or the file's guard fails.
- **Suite stays green on every commit:** a failing test is committed together with the code that makes it pass.
- **Environment.** No shared environment is configured, so no task needs a lease and every task is proved in this checkout. No task runs on the engineer's host. There is no wiki module: no wiki page changes.
- **Documentation moved by the change:** `docs/handoff.md` (the sentence on the hosted-session lock take, which names `timeout 8`) and the changelog fragment `changelog.d/367.md` (Task 5); `docs/wiki.md` (the sentence on the 60-second cut-off of each wiki git call) and `docs/updating.md` (the sentence on the 20-second release lookup) (Task 7). No other page under `docs/`, the README or the man page says one of these seven calls is bounded by `timeout` alone; `docs/troubleshooting.md` and `.devcontainer/README.md` name a 60-second git call without naming a binary and stay as they are.
- **No test reaches the network.** A case that makes `wiki.sh status` or doctor's `wiki` check run points the wiki URL at a local bare repository first, as the file's existing cases do (Task 6).
- **Proof of done** for every task is a command of the `shell` suite. The suite has no `filter`; its `test` command is `bash tests/run.sh`, whose optional pattern argument runs only the test files whose name contains it. The full `bash tests/run.sh`, `scripts/containers.sh --check` and `shellcheck` close Task 5.
- **Out of scope** (from the issue): the `review.sh status` exit-127 bug (#355, landed); adding a bound to any command that has none today.

## Review Focus

Inputs the criteria imply but do not spell out; each has its assertion in the task named.

- **Both binaries on `PATH`:** `timeout` is used and `gtimeout` is never called (one case per file in Tasks 1 to 4).
- **The existing no-`timeout` cases on a Mac with coreutils:** `doctor_plugin_allow_asks_origin_without_timeout` hides only `timeout`, and `hook_bounds_the_take` skips when `timeout` is absent even if `gtimeout` could bound it; the first now hides both, the second skips only when neither exists (Task 1, Task 2).
- **`set -e` and an empty answer:** `bin=$(codeo_timeout_bin)` never ends a `set -euo pipefail` script, and an empty bound array expands as `${bound[@]+"${bound[@]}"}` (Task 1).
- **The hook must stay silent and exit 0** when `lib/env.sh` cannot be sourced or the helper is missing: the take then runs unbounded, as it does today without `timeout` (Task 2).
- **A clean environment:** `install.sh` and `codeo` are tested under `env -i`, so a stub cannot be told where to log through `TIMEOUT_STUB_LOG`; those cases write their own logging stand-in whose log path is fixed in its text or comes from `STUB_DIR` (Task 4).

## File Structure

| Path | Change |
|---|---|
| `scripts/doctor.sh` | the `plugin-allow` and `wiki` bounds come from `codeo_timeout_bin`; the stale comment |
| `scripts/wiki.sh` | `net_git` takes its binary from `codeo_timeout_bin` |
| `scripts/live.sh` | `bounded` takes its binary from `codeo_timeout_bin` |
| `tests/doctor.test.sh`, `tests/wiki.test.sh`, `tests/live.test.sh` | new cases; one existing doctor case tightened; the doctor and wiki cases use a local wiki (Task 6) |
| `hooks/live-signal.sh` | sources `lib/env.sh` in the no-lock branch; bound from the helper; header comment |
| `tests/live-signal.test.sh` | three new cases; the skip condition of `hook_bounds_the_take` |
| `templates/containers/.devcontainer/codeo-serve.sh`, `.devcontainer/codeo-serve.sh` | `git_t` inline lookup; next revision |
| `templates/containers/.devcontainer/codeo`, `.devcontainer/codeo` | `upd_git` inline lookup; next revision |
| `templates/containers.manifest` | the two new revisions and hashes |
| `install.sh` | `remote_git` inline lookup |
| `tests/serve.test.sh`, `tests/codeo-command-update-2.test.sh`, `tests/install.test.sh` | three new cases each |
| `docs/handoff.md` | the hosted-session take is bounded by `timeout 8`, or `gtimeout 8` |
| `docs/wiki.md`, `docs/updating.md` | the wiki git calls and the release lookup are bounded by `timeout`, or `gtimeout` (Task 7) |
| `changelog.d/367.md` | the changelog fragment |

---

### Task 1: `doctor.sh`, `wiki.sh` and `live.sh` take their binary from `codeo_timeout_bin`

Runs in this checkout. Files: `scripts/doctor.sh`, `scripts/wiki.sh`, `scripts/live.sh`, `tests/doctor.test.sh`, `tests/wiki.test.sh`, `tests/live.test.sh`.

**Interfaces.** Consumes `codeo_timeout_bin` (`lib/env.sh`; all three scripts already source it), `tests/fixtures/stub-timeout.sh` (logs `<name called as> <arguments>` to `$TIMEOUT_STUB_LOG`, then runs the command) and `path_without <dest-dir> <name>…` (`tests/fixtures/path-without.sh`). Produces no new name.

- [ ] **Step 1: The doctor cases.** In `tests/doctor.test.sh`, modelled on `doctor_agy_uses_gtimeout_when_timeout_is_absent` (a `gtimeout` symlink to the stub in its own directory, `PATH="<that dir>:$(path_without "$work/<fresh dir>" timeout gtimeout)"`, `TIMEOUT_STUB_LOG` set for the run), add and register:
  - `doctor_plugin_allow_uses_gtimeout_when_timeout_is_absent`: the origin and config of `doctor_plugin_allow_asks_origin_without_timeout`. Asserts the row `ok plugin-allow: o/codeo@v1.0.0`, a log line `gtimeout 20 git ls-remote --symref origin HEAD` (whole line), and no log line starting `timeout `.
  - `doctor_wiki_uses_gtimeout_when_timeout_is_absent`: the config of `doctor_wiki_reports_each_state_as_ok` (`wiki.publish` true). Asserts a log line matching `^gtimeout 40 bash .*/scripts/wiki\.sh status$`, no log line starting `timeout `, and an `ok wiki: ` row.
  - `doctor_bounds_prefer_timeout`: both `timeout` and `gtimeout` symlinked to the stub, `wiki.publish` true and the `plugin-allow` origin as above. Asserts log lines starting `timeout 20 git ls-remote` and `timeout 40 bash`, and no line starting `gtimeout `.
  - Tighten `doctor_plugin_allow_asks_origin_without_timeout`: build its `PATH` with `path_without "$work/<fresh dir>" timeout gtimeout` and also assert `gtimeout` is not found on it.
- [ ] **Step 2: The wiki cases.** In `tests/wiki.test.sh`, with the file's `new_repo`, `git_shim` and `run_wiki`, add and register:
  - `net_git_uses_gtimeout_when_timeout_is_absent`: `run_wiki status` with only the `gtimeout` stub. Asserts a log line matching `^gtimeout [0-9]+ git ls-remote ` and none starting `timeout `.
  - `net_git_runs_unbounded_without_a_timeout_binary`: both hidden, `git_shim ls-remote "<the 'Could not resolve host' text of clone_names_any_other_ls_remote_failure>" 128`, `run_wiki clone <dir>`. Asserts exit 1 and the same `codeo: cannot reach the wiki — …` line that case asserts.
  - `net_git_prefers_timeout`: both stubs on `PATH`, `run_wiki status`. Asserts a log line matching `^timeout [0-9]+ git ls-remote ` and none starting `gtimeout `.
- [ ] **Step 3: The live cases.** In `tests/live.test.sh`, in the file's straight-line style (`case_desc=…`, `new_world; clone_with_lock 104 container codeo-104`, `run beat --force`), with the `PATH` built after the file's own stubs are on it so they still win:
  - `beat_bounds_with_gtimeout_when_timeout_is_absent`: only the `gtimeout` stub, `CODEO_LIVE_PUSH_TIMEOUT=7`. Asserts exit 0, a log line starting `gtimeout 7 `, none starting `timeout `.
  - `beat_publishes_without_a_timeout_binary`: both hidden. Asserts exit 0, empty stderr and a published signal (`signals` not empty).
  - `beat_prefers_timeout`: both stubs, `CODEO_LIVE_PUSH_TIMEOUT=7`. Asserts a log line starting `timeout 7 ` and none starting `gtimeout `.
- [ ] **Step 4: Run, expect failure.** `bash tests/run.sh doctor`, `bash tests/wiki.test.sh`, `bash tests/live.test.sh` — expected: the `…uses_gtimeout…` and `beat_bounds_with_gtimeout…` cases fail (no `gtimeout` line in the log); the no-binary and prefers-`timeout` cases already pass.
- [ ] **Step 5: `scripts/doctor.sh`.** `plugin-allow` (lines 109-111): `allow_bound=()`, `allow_bin=$(codeo_timeout_bin)`, `[[ -z $allow_bin ]] || allow_bound=("$allow_bin" 20)`; the comment becomes `Bounded by timeout, or gtimeout when timeout is absent; with neither (stock macOS) the lookup runs without a bound.` `wiki` (lines 816-817): the same with `wiki_bin` and `40`. The lines that run the commands are unchanged.
- [ ] **Step 6: `scripts/wiki.sh` `net_git`.** `local bin; bin=$(codeo_timeout_bin)`; when not empty, `GIT_TERMINAL_PROMPT=0 "$bin" "${net_limit:-60}" git "$@"`, else the existing unbounded line. Comment: `git with no credential prompt and a time limit (net_limit seconds, default 60) under timeout, or gtimeout when timeout is absent; no limit when neither exists.`
- [ ] **Step 7: `scripts/live.sh` `bounded`.** The same lookup: `"$bin" "$push_timeout" "$@"` when not empty, else `"$@"`. Comment: `Runs a command with the push timeout under timeout, or gtimeout when timeout is absent; unbounded with neither.`
- [ ] **Step 8: Run, expect success.** The three commands of Step 4 — expected: each prints `all cases passed`.
- [ ] **Step 9: Commit** `feat: doctor's plugin-allow and wiki checks, wiki.sh and live.sh bound with gtimeout when timeout is absent (#367)` — the six files, staged by name.

**Proof of done:** `bash tests/run.sh doctor`, `bash tests/wiki.test.sh` and `bash tests/live.test.sh` each print `all cases passed` and exit 0, and `grep -c 'command -v timeout' scripts/doctor.sh scripts/wiki.sh scripts/live.sh` prints `0` for each file.

### Task 2: The beat hook bounds its lock take with either binary

Runs in this checkout. Files: `hooks/live-signal.sh`, `tests/live-signal.test.sh`.

**Interfaces.** Consumes `codeo_timeout_bin` and the two fixtures of Task 1's Interfaces. In the test file: `new_world_with_dossier`, `stub_plugin` (copies `hooks`, `scripts`, `lib` to `$stub` and replaces `lock.sh` with a stub that logs its arguments to `$stub/log`), `ups`, `hook`. The session id in use is `cse_abcdef0123456789`, so the take's arguments are `take web abcdef0123456789`.

- [ ] **Step 1: The cases,** before `hook_bounds_the_take`, each in the subshell form the neighbouring cases use (`CLAUDE_CODE_REMOTE=true`, the session id, `hook=$stub/hooks/live-signal.sh`, `hook beat "$(ups "$clone")"`), with `PATH` and `TIMEOUT_STUB_LOG=$scratch_root/tlog` exported inside it:
  - `hook_takes_under_gtimeout_when_timeout_is_absent`: only the `gtimeout` stub. Asserts exit 0; the log's one line equals `gtimeout 8 bash $stub/hooks/../scripts/lock.sh take web abcdef0123456789`; `$stub/log` holds one line.
  - `hook_takes_unbounded_without_a_timeout_binary`: both hidden. Asserts exit 0, empty stdout and stderr, and `$stub/log` is the one line `take web abcdef0123456789`.
  - `hook_take_prefers_timeout`: both stubs. Asserts the log's one line starts `timeout 8 bash ` and no line starts `gtimeout `.
  - `hook_takes_unbounded_when_the_library_is_missing`: after `stub_plugin`, `rm "$stub/lib/env.sh"`, only the `gtimeout` stub on `PATH`. Asserts exit 0, empty stdout and stderr, `$stub/log` holds one line, and the timeout log is empty or absent.
- [ ] **Step 2: The skip.** `hook_bounds_the_take` skips only when neither `timeout` nor `gtimeout` is installed; its message becomes `no timeout or gtimeout binary installed`.
- [ ] **Step 3: Run, expect failure.** `bash tests/live-signal.test.sh` — expected: `hook_takes_under_gtimeout_when_timeout_is_absent` fails (empty timeout log); the other new cases pass.
- [ ] **Step 4: The hook.** In the no-lock branch, replace `command -v timeout > /dev/null 2>&1 && bound=(timeout 8)` with: source `"$here/lib/env.sh"` with stderr discarded (a `# shellcheck source=../lib/env.sh` line above it), `bin=$(codeo_timeout_bin 2> /dev/null) || bin=`, and `[[ -z $bin ]] || bound=("$bin" 8)`. Nothing else in the branch changes. In the header comment, `bounded by `timeout 8` when that exists` becomes `bounded by `timeout 8`, or `gtimeout 8` when `timeout` is absent (unbounded with neither)`.
- [ ] **Step 5: Run, expect success.** `bash tests/live-signal.test.sh` — expected: `all cases passed`.
- [ ] **Step 6: Commit** `feat: the beat hook bounds its lock take with gtimeout when timeout is absent (#367)` — the two files, staged by name.

**Proof of done:** `bash tests/run.sh live-signal` prints `all cases passed` and exits 0.

### Task 3: `codeo-serve.sh` `git_t`

Runs in this checkout. Files: `templates/containers/.devcontainer/codeo-serve.sh`, `.devcontainer/codeo-serve.sh`, `templates/containers.manifest`, `tests/serve.test.sh`.

**Interfaces.** Consumes the two fixtures (the file already sources `path-without.sh` inside cases, and `req` runs with `PATH="${run_path:-$scratch/bin:$PATH}"`). The stub git logs `git <args>` to `$calls`; the configured repository URL is `https://example.invalid/codeo.git`. Produces the inline lookup form Task 4 repeats.

- [ ] **Step 1: The cases** in `tests/serve.test.sh`, listed in `cases=( … )`. Each builds `d=$(path_without "$scratch/<fresh dir>" timeout gtimeout)` and runs `run_path=… TIMEOUT_STUB_LOG=<log> req "start 5 feat/5-x"`:
  - `t_git_checks_run_under_gtimeout_when_timeout_is_absent`: `run_path="<gtimeout stub dir>:$scratch/bin:$d"`. Asserts the log line `gtimeout 60 git ls-remote --exit-code --heads -- https://example.invalid/codeo.git refs/heads/feat/5-x` (whole line), no line starting `timeout `, and a `git ls-remote` line in `$calls`.
  - `t_git_checks_run_without_a_timeout_binary`: `run_path="$scratch/bin:$d"`. Asserts a `git ls-remote` line in `$calls` and the same `rc` as the same request run with the default `PATH`.
  - `t_git_checks_prefer_timeout`: both stubs. Asserts a log line starting `timeout 60 git ls-remote ` and none starting `gtimeout `.
- [ ] **Step 2: Run, expect failure.** `bash tests/serve.test.sh` — expected: `FAIL t_git_checks_run_under_gtimeout_when_timeout_is_absent`.
- [ ] **Step 3: The template.** In `templates/containers/.devcontainer/codeo-serve.sh`, `git_t` takes the inline lookup of Global Constraints with `60`. Comment: `git_t <git args>: git, bounded by timeout 60, or gtimeout 60 when timeout is absent, and unbounded with neither; never asks for credentials.`
- [ ] **Step 4: Stamp and refresh.** `bash tools/man-embed.sh`, then `bash scripts/containers.sh --stamp` — expected: `containers: stamped .devcontainer/codeo-serve.sh 53` — then `bash scripts/containers.sh --force`.
- [ ] **Step 5: Run, expect success.** `bash tests/run.sh serve` and `bash tests/run.sh template-manifest` — expected: `all cases passed`; `bash scripts/containers.sh --check` — expected: every line `containers: ok …`, exit 0.
- [ ] **Step 6: Commit** `feat: codeo-serve.sh bounds its git checks with gtimeout when timeout is absent (#367)` — the four files, staged by name.

**Proof of done:** `bash tests/run.sh serve` prints `all cases passed` and exits 0 (it runs `serve.test.sh`, `serve-portable.test.sh` and `serve-sshd.test.sh`), and `bash scripts/containers.sh --check` exits 0.

### Task 4: `codeo` `upd_git` and `install.sh` `remote_git`

Runs in this checkout. Files: `templates/containers/.devcontainer/codeo`, `.devcontainer/codeo`, `templates/containers.manifest`, `install.sh`, `tests/codeo-command-update-2.test.sh`, `tests/install.test.sh`.

**Interfaces.** Consumes the inline lookup form (Global Constraints). Both scripts are tested under `env -i`, so `tests/fixtures/stub-timeout.sh` cannot be told where to log; each case writes this stand-in instead, under the name it needs:

```bash
#!/bin/bash
echo "${0##*/} $*" >>"<log file>"
shift
exec "$@"
```

`<log file>` is `$cm_dir/calls` for `codeo` (written into the text with `printf`, as `update_setup` writes its git stub) and `$STUB_DIR/timeout-calls` for `install.sh` (`STUB_DIR` passes through `in_run`).

- [ ] **Step 1: The `codeo update` cases** in `tests/codeo-command-update-2.test.sh`, listed in its `cases=( … )`. Each calls `update_setup "$current"`, removes `timeout` and `gtimeout` from `$cm_dir/sys`, and runs `cm_run update` (releases mode, as `t_update_unreadable_releases_refused` does, with the default repository so the lookup succeeds):
  - `t_update_release_lookup_uses_gtimeout_when_timeout_is_absent`: the stand-in as `$cm_dir/bin/gtimeout`. Asserts a `calls` line starting `gtimeout 20 git ls-remote ` and none starting `timeout `.
  - `t_update_release_lookup_runs_without_a_timeout_binary`: no stand-in. Asserts a `calls` line starting `git ls-remote `, none starting `timeout ` or `gtimeout `, and exit status 0.
  - `t_update_release_lookup_prefers_timeout`: the stand-in as both `$cm_dir/bin/timeout` and `$cm_dir/bin/gtimeout`. Asserts a `calls` line starting `timeout 20 git ls-remote ` and none starting `gtimeout `.
- [ ] **Step 2: The `install.sh` cases** in `tests/install.test.sh`, listed in its `cases=( … )`. Each calls `in_setup <name>`, seeds `$STUB_DIR/tags` as `t_latest_is_highest_release` does, then `in_hide timeout` (the scratch `bin/` never holds `gtimeout`) and `in_run`:
  - `t_release_lookup_uses_gtimeout_when_timeout_is_absent`: the stand-in as `$in_dir/bin/gtimeout`. Asserts the `timeout-calls` line `gtimeout 20 git ls-remote --tags --refs https://github.com/kbajpai/codeo v*` (whole line, fixed string) and what `t_latest_is_highest_release` asserts about the chosen release.
  - `t_release_lookup_runs_without_a_timeout_binary`: no stand-in. Asserts the `ls-remote` line in `$STUB_DIR/git-calls` and the same release chosen.
  - `t_release_lookup_prefers_timeout`: the stand-in as both names. Asserts a `timeout-calls` line starting `timeout 20 git ls-remote ` and none starting `gtimeout `.
- [ ] **Step 3: Run, expect failure.** `bash tests/codeo-command-update-2.test.sh` and `bash tests/install.test.sh` — expected: the two `…uses_gtimeout…` cases fail; the others pass.
- [ ] **Step 4: The code.** `upd_git` in `templates/containers/.devcontainer/codeo` and `remote_git` in `install.sh` take the inline lookup with `20`, keeping `GIT_TERMINAL_PROMPT=0` and `</dev/null` on both branches. `upd_git`'s comment ends `giving up after 20 s under timeout, or gtimeout when timeout is absent (no limit with neither).`; `remote_git`'s gains the same clause.
- [ ] **Step 5: Stamp and refresh.** `bash tools/man-embed.sh`, `bash scripts/containers.sh --stamp` — expected: `containers: stamped .devcontainer/codeo 95` — then `bash scripts/containers.sh --force`.
- [ ] **Step 6: Run, expect success.** `bash tests/run.sh codeo-command`, `bash tests/run.sh install`, `bash tests/run.sh template-manifest`, `bash tests/run.sh cmd-mode` — expected: `all cases passed`; `bash scripts/containers.sh --check` exits 0.
- [ ] **Step 7: Commit** `feat: codeo update and install.sh bound their release lookup with gtimeout when timeout is absent (#367)` — the six files, staged by name.

**Proof of done:** `bash tests/run.sh codeo-command` and `bash tests/run.sh install` each print `all cases passed` and exit 0, and `bash scripts/containers.sh --check` exits 0.

### Task 5: The reference, the changelog and the whole suite

Runs in this checkout. Files: `docs/handoff.md`, `changelog.d/367.md`. Documentation task; the *why* stays in this plan.

- [ ] **Step 1: `docs/handoff.md`** (line 342, the hosted-session lock take): `bounded by `timeout 8` where `timeout` exists (without it the take is unbounded and the harness's 10-second limit ends it)` becomes `bounded by `timeout 8`, or `gtimeout 8` when `timeout` is absent (with neither the take is unbounded and the harness's 10-second limit ends it)`. Present tense, no issue number.
- [ ] **Step 2: The changelog fragment** `changelog.d/367.md`, in the form of `changelog.d/355.md`:

```markdown
Safe to bump mid-workflow: yes

- `/codeo:doctor`'s `plugin-allow` and `wiki` checks, `wiki.sh`, the live-session signal and its hook, `codeo serve`, `codeo update` and `install.sh` bound their git and network calls with `gtimeout` when `timeout` is absent (macOS with Homebrew's coreutils); with neither they run unbounded as before (#367).
```

- [ ] **Step 3: No site is left.** `grep -rn 'command -v timeout' scripts hooks install.sh templates/containers .devcontainer/codeo .devcontainer/codeo-serve.sh` — expected: only lines that also test `gtimeout` (the three inline lookups).
- [ ] **Step 4: Run everything.** `bash tests/run.sh` — expected: `all cases passed`. `bash scripts/containers.sh --check` — expected: exit 0. `shellcheck scripts/doctor.sh scripts/wiki.sh scripts/live.sh hooks/live-signal.sh install.sh templates/containers/.devcontainer/codeo templates/containers/.devcontainer/codeo-serve.sh tests/doctor.test.sh tests/wiki.test.sh tests/live.test.sh tests/live-signal.test.sh tests/serve.test.sh tests/codeo-command-update-2.test.sh tests/install.test.sh` — expected: no finding on a line this branch adds or changes (`git diff main --unified=0` gives the lines). These files carry findings on `main` today, which are #366's to settle, not this plan's. A failure in a file this plan does not touch (an inventory, links or changelog guard, say) is fixed here only if this change caused it; otherwise it is reported, not patched.
- [ ] **Step 5: Commit** `docs: the hosted-session lock take is bounded by timeout or gtimeout; changelog (#367)` — the two files, staged by name.

**Proof of done:** `bash tests/run.sh` prints `all cases passed` and exits 0, `bash scripts/containers.sh --check` exits 0, and `bash tests/run.sh links` prints `all cases passed` (the documentation's links resolve).

### Task 6: The new doctor and wiki cases stay off the network

Runs in this checkout. Files: `tests/doctor.test.sh`, `tests/wiki.test.sh`. Test-only: no script changes, so there is no failing-first step; each changed case must pass with its stricter assertion.

**Interfaces.** Consumes, in `tests/doctor.test.sh`: the wiki redirect of `doctor_wiki_reports_each_state_as_ok` (a bare repository `wbare="$work/wiki-bare.git"` made with `git init -q --bare`, and `GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0="url.$wbare.insteadOf" GIT_CONFIG_VALUE_0="https://github.com/acme/widgets.wiki.git"` set for the `run`). In `tests/wiki.test.sh`: `new_wiki` (`tests/fixtures/wiki-lib.sh`), which builds a local wiki, sets `wbare` and points the wiki URL at it, and the file's `timeout_stubs`.

- [ ] **Step 1: `doctor_wiki_uses_gtimeout_when_timeout_is_absent` and `doctor_bounds_prefer_timeout`.** Each makes the bare repository (a fresh directory under `$work`, declared `local`) and runs with the three `GIT_CONFIG_*` variables above. The assertion `grep -q '^ok wiki: '` becomes `grep -qxF 'ok wiki: reachable'` in the first, and the second gains the same assertion. The log assertions stay as they are.
- [ ] **Step 2: A neither case for doctor's `wiki` check.** Add and register `doctor_wiki_runs_without_a_timeout_binary`: `wiki.publish` true, the same redirect, `PATH=$(path_without "$work/<fresh dir>" timeout gtimeout)`, no stub. Asserts `timeout` and `gtimeout` are not found on that `PATH`, and the row `ok wiki: reachable` (whole line).
- [ ] **Step 3: `net_git_uses_gtimeout_when_timeout_is_absent` and `net_git_prefers_timeout`.** Each declares `wbare` among its locals and calls `new_wiki` after `new_repo`, so it no longer depends on variables an earlier case exported. Each also asserts `remote=reachable` in `$out`. The log assertions stay as they are.
- [ ] **Step 4: A success path for the neither case.** Add and register `net_git_succeeds_without_a_timeout_binary`: `new_repo`, `new_wiki`, `wiki.publish` true, `timeout_stubs` with no names, `PATH=$stub_path run_wiki status`. Asserts exit 0 and `remote=reachable` in `$out`. `net_git_runs_unbounded_without_a_timeout_binary` stays as it is.
- [ ] **Step 5: Prove the cases are self-contained.** Run each changed or new wiki case alone the way the file's `for c in …` loop runs one (the file's own single-case form if it has one; otherwise a temporary one-name loop that is not committed), with `GIT_CONFIG_COUNT`, `GIT_CONFIG_KEY_0` and `GIT_CONFIG_VALUE_0` unset in the calling shell — expected: each passes.
- [ ] **Step 6: Run.** `bash tests/run.sh doctor` and `bash tests/wiki.test.sh` — expected: `all cases passed`.
- [ ] **Step 7: Commit** `test: the gtimeout cases of doctor and wiki.sh use a local wiki and cover the neither path (#367)` — the two files, staged by name.

**Proof of done:** `bash tests/run.sh doctor` and `bash tests/wiki.test.sh` each print `all cases passed` and exit 0, and `grep -c 'ok wiki: reachable' tests/doctor.test.sh` prints a number at least 3 higher than `git show main:tests/doctor.test.sh | grep -c 'ok wiki: reachable'`.

### Task 7: The wiki and updating pages name both binaries

Runs in this checkout. Files: `docs/wiki.md`, `docs/updating.md`. Documentation task; the *why* stays in this plan. Present tense, no issue number, no "now".

- [ ] **Step 1: `docs/wiki.md`** (line 114): `is cut off after 60 seconds where `timeout` exists, and is otherwise not bounded` becomes `is cut off after 60 seconds under `timeout`, or `gtimeout` when `timeout` is absent, and is not bounded when neither exists`.
- [ ] **Step 2: `docs/updating.md`** (line 221): `which gives up after 20 seconds where `timeout` is installed` becomes `which gives up after 20 seconds under `timeout`, or `gtimeout` when `timeout` is absent (with neither it is not bounded)`.
- [ ] **Step 3: No page is left.** `grep -rnE 'where .timeout. (exists|is installed)' docs/*.md README.md CONTRIBUTING.md .devcontainer/README.md` — expected: no output.
- [ ] **Step 4: Run everything.** `bash tests/run.sh` — expected: `all cases passed`. `tests/wiki-fingerprint.test.sh` has a case bounded by 8 wall-clock seconds that can fail on a loaded machine; if it alone fails, run `bash tests/wiki-fingerprint.test.sh` by itself and report both results. `bash scripts/containers.sh --check` — expected: exit 0.
- [ ] **Step 5: Commit** `docs: the wiki git calls and the release lookup are bounded by timeout or gtimeout (#367)` — the two files, staged by name.

**Proof of done:** `bash tests/run.sh links` prints `all cases passed` and exits 0, the `grep` of Step 3 prints nothing, and `bash tests/run.sh` prints `all cases passed`.

## Acceptance criteria → tasks

| Criterion | Where |
|---|---|
| Only `gtimeout` on `PATH`: each of the seven call sites runs under `gtimeout` | Task 1 (doctor ×2, `wiki.sh`, `live.sh`), Task 2 (hook), Task 3 (`codeo-serve.sh`), Task 4 (`codeo`, `install.sh`): the `…gtimeout_when_timeout_is_absent` cases |
| Neither on `PATH`: each site still succeeds unbounded | The `…without_a_timeout_binary` cases of Tasks 1 to 4 and Task 6, and the tightened `doctor_plugin_allow_asks_origin_without_timeout` |
| `timeout` on `PATH`: unchanged | The `…prefer(s)_timeout` cases of Tasks 1 to 4, and every existing case |
| `scripts/containers.sh --check`, `bash tests/serve-portable.test.sh`, `bash tests/run.sh` pass with new cases; `shellcheck` clean | Task 3 and Task 4 (stamp, `--check`, `serve`), Task 5 Step 4 |
