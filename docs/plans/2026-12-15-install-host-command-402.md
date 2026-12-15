# One-command install of the codeo host command, man page and completions (#402) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** `install.sh` installs the `codeo` host command, its man page, its bash and zsh completions and its six helper scripts, all verified against the release's `SHA256SUMS`, and the two Claude Code plugins when `claude` is on the host, in one command, with `--cli-only` and `--plugin-only` to narrow it.

**Architecture:** `install.sh` gains a second, independent half beside the plugin half it has today. One release tag is resolved once and feeds both halves. The CLI half downloads everything into a temporary directory, verifies every file against `SHA256SUMS` (the rules of `cmd_update` in `.devcontainer/codeo`), generates the completions with the staged `codeo`, and only then renames the files into place, so a refusal changes nothing. The prerequisite check becomes mode-dependent.

**Tech Stack:** bash 4.3 (the prerequisite check keeps to bash 3.2 syntax), `curl`, `git ls-remote`, `sha256sum` or `shasum`, `cmp`; tests are `tests/install.test.sh` with a scratch `PATH` of stubs.

**Spec:** issue #402; decisions in `.codeo/402/plan.md` (Q1: install all six helpers; Q2: stop with exit 1 when `claude` is present and a plugin tool is missing). No reference doc: nothing here outlives the change.

## Global Constraints

- **Out of scope, kept out:** no edit of `~/.bashrc`, `~/.bash_profile` or `~/.zshrc`; no install of system prerequisites; no change to `codeo update` (#406). `.devcontainer/codeo` is not touched.
- **Invariants:** the repository has no invariants document (`.invariants` is unset), so there is no check to make.
- **Where files go (as `codeo update` and the quick start have them):** `~/.local/bin/codeo` (mode 755), `~/.local/share/man/man1/codeo.1`, `~/.local/share/bash-completion/completions/codeo`, `~/.local/share/zsh/site-functions/_codeo`, and the six helpers `codeo-container.sh`, `codeo-sandbox.sh` (from `.sbx/`), `codeo-host.sh`, `codeo-track.sh`, `codeo-serve.sh`, `codeo-pool.sh` (mode 755) in `${CODEO_HOME:-$HOME/codeo}`, made absolute against `$PWD` when relative. With `CODEO_HOME` unset and `~/codeo/.git` present the run stops with `install: ~/codeo is a git checkout; set CODEO_HOME to the directory codeo should keep its files in`, before anything is written.
- **Source:** `https://raw.githubusercontent.com/kbajpai/codeo/<tag>/<repo-path>`, each fetch with `curl --connect-timeout 10 --max-time 60 -fsSL`. No `CODEO_RAW_URL` in `install.sh`.
- **Verification (same rules as `cmd_update`):** `SHA256SUMS` HTTP 404 gives one note, `install: this release publishes no SHA256SUMS; the downloads were not verified`, and the install goes on; any other status, a timeout (curl exit 28) or another curl failure stops with `install: could not fetch SHA256SUMS: <HTTP n | timed out | curl exit n>; nothing changed`; with sums loaded, a file whose hash differs stops with `install: <repo-path> does not match SHA256SUMS; nothing changed` and a file the sums omit with `install: <repo-path> is not listed in SHA256SUMS; nothing changed`; with neither `sha256sum` nor `shasum`, `install: neither sha256sum nor shasum is installed; nothing changed`. Every refusal is exit 1 and happens before the first file is written.
- **Content checks:** scripts non-empty and starting `#!`; the man page non-empty and starting `.`. `codeo`, `codeo-container.sh`, `codeo-sandbox.sh`, `codeo-host.sh` and `codeo-track.sh` are required (404 stops the run, `nothing changed`). `codeo-serve.sh`, `codeo-pool.sh` and `codeo.1` that answer 404 are skipped with `install: <name> is not in <tag>; skipped`; a `codeo` whose `completion` command fails or prints nothing starting with `#` gets `install: the <bash|zsh> completion was not written: <why>` and the run goes on.
- **Idempotence:** a destination that is a regular file with identical bytes and, for scripts, the executable bit is left alone. A destination that is a symbolic link is always replaced by a regular file, and the check for `-L` comes before `cmp` (a link to an identical file counts as different), with one note naming the old target. A run that writes nothing prints `nothing changed` and exits 0.
- **Modes:** `--cli-only` and `--plugin-only` together, and `--cli-only` with `--scope`, are usage errors (exit 2, before any command runs). `--cli-only` needs bash 4.3, `git`, `curl`, `cmp` and a hash tool, and never `jq`, `gh` or `claude`. `--plugin-only` needs what the installer needs today (bash 4.3, `jq`, `git`, `gh`, `claude`), does not need `curl`, does not look at `CODEO_HOME` or `~/codeo`, and writes nothing under `~/.local` or the runtime directory. The default mode installs the CLI, and the plugins too when `claude` is on `PATH`: with `claude` present and any of `jq`, `git`, `gh` missing it names every missing tool, installs nothing and exits 1 with the closing line `install: nothing was installed. Install the tools above with your system's package manager, or run install.sh --cli-only to install the codeo command alone.`; with `claude` absent it needs only `git`, `curl`, `cmp` and a hash tool, installs the CLI and prints once `install: host Claude plugins skipped: claude is not installed (the containers install their own)`.
- **Hints, never edits:** when `~/.local/bin` is not on `PATH`, the lines `install: ~/.local/bin is not on your PATH; add this line to your shell profile:` and `install: export PATH="$HOME/.local/bin:$PATH"`; when the man page or a completion was newly written, one line `install: for man codeo and tab completion, set your shell up once: see docs/quickstart.md#3-install-the-codeo-command`.
- **Messages:** every line starts `install: `. Each file written prints `install: wrote <absolute path>`. The final line is `install: done - <parts>` or `install: nothing changed - <parts>`, `<parts>` being `codeo command v<ver>` (CLI half, `<ver>` the staged `codeo`'s `CODEO_VERSION`) and, with plugins, the unchanged `codeo v<x>, <scope> scope, superpowers <y>`, joined by `, `. A `--plugin-only` run prints exactly what it prints today. The "restart any Claude Code sessions" line follows only a plugin change.
- **Ordering:** the release is resolved once; the CLI half runs before the plugin half; a plugin failure after the CLI was installed leaves the CLI and exits 1 with claude's last line, as today.
- **Documentation:** `docs/quickstart.md`, `docs/installing.md`, `docs/updating.md`, `docs/home-checkout.md`, `README.md` and `.devcontainer/README.md` say `install.sh` is the single install command (Task 6). `docs/troubleshooting.md` and the `/codeo:doctor` remedy line (`install.sh | bash -s -- --version <ref>`, pinned by `tests/doctor.test.sh`) stay as they are: that command now also brings the host command to the same release, which is what the remedy wants.
- **Order of work:** every task is proved by the `shell` suite. No task needs the shared environment (`.environment.resource` is unset) and none runs on the engineer's own host. `SHA256SUMS` is not edited: `tools/release.sh` writes it at release.

## Review Focus

- `--cli-only` on a host with no `claude` or `jq` on `PATH`: succeeds, never mentions either (Task 3).
- A `SHA256SUMS` that lists the wrong hash for the *last* file (a helper or the man page), after the earlier files verified: nothing at all is written, not even the earlier files (Task 3).
- `~/.local/bin/codeo` is a symbolic link to a file identical to the release's `codeo`: replaced by a regular file; the link target is untouched (Task 4).
- A re-run at the same release, with the plugins installed and a different `HOME` layout (completion directories already present): `nothing changed`, exit 0, no file's mtime moves (Task 4).
- `--plugin-only` on a host whose `~/codeo` is a git checkout and which has no `curl`: succeeds and creates neither `~/.local` nor `~/codeo` (Task 5).
- A plain run with `claude` present and `gh` missing: exit 1, every missing tool named, `~/.local` not created, no `claude` call (Task 5).

---

## File structure

- Modify `install.sh`: argument parsing and help (Task 1); the CLI half, a block of functions between `resolve_release` and the plugin functions: `cli_home`, `cli_curl`, `cli_fetch_sums`, `cli_verify`, `cli_stage`, `cli_install_file`, `cli_completions`, `cli_hints`, `install_cli` (Tasks 3-4); the mode-aware prerequisite check and `main` (Task 5).
- Modify `tests/install.test.sh`: scratch release fixture and `curl` stub (Task 2), new cases (Tasks 1-5), existing cases keep running the plugin half by running with `--plugin-only` (Task 5).
- Modify `tests/script-help.test.sh`: `install.sh` documents `CODEO_HOME` (Task 1).
- Modify docs (Task 6) and add `changelog.d/402.md` (Task 6).

```mermaid
flowchart TD
  A[parse args] --> B{prerequisites by mode}
  B -- fail --> X[name every missing tool, exit 1]
  B --> C[resolve release once]
  C --> D{CLI wanted?}
  D -- yes --> E[stage: fetch SHA256SUMS and 12 files, verify all]
  E -- refusal --> Y[exit 1, nothing written]
  E --> F[rename into place, completions from staged codeo]
  D -- no --> G
  F --> G{plugins wanted and claude present?}
  G -- yes --> H[superpowers, then codeo plugin]
  G -- no, default mode --> I[one skip note]
  H --> J[summary]
  I --> J
```

### Task 1: Flags, usage line and help

**Files:**
- Modify: `install.sh` (`usage_text`, `help_text`, `parse_args`)
- Test: `tests/install.test.sh`, `tests/script-help.test.sh`

**Interfaces:**
- Produces: globals `want_cli` and `want_plugins` (each `1` or `0`, set by `parse_args`), `mode` (`all`, `cli` or `plugin`), `scope_given` (`1` when `--scope` was passed). Later tasks read these.
- Produces: `usage_text` = `install: usage: install.sh [--version vX.Y.Z] [--scope user|project] [--cli-only | --plugin-only]`.

- [ ] **Step 1: Write the failing tests** in `tests/install.test.sh`: change `usage_line` (line 36) to the new usage text, and add `t_cli_only_conflicts` (`--cli-only --plugin-only` and `--plugin-only --cli-only` each `expect_usage_error`), `t_cli_only_rejects_scope` (`--cli-only --scope user` is `expect_usage_error`; `--plugin-only --scope project` outside a repository is not a usage error), `t_help_lists_modes_and_codeo_home` (`--help` stdout contains `--cli-only`, `--plugin-only`, `CODEO_HOME` and `~/.local/bin/codeo`, still passes `expect_sectioned_help`). In `tests/script-help.test.sh` change the `install.sh` environment list (line 80) to `CLAUDE_CONFIG_DIR CODEO_HOME` and its reader (line 86) to `grep -oE '\$\{?(CLAUDE_CONFIG_DIR|CODEO_HOME)'`. Add the three cases to the `cases=( … )` array.
- [ ] **Step 2: Run to verify it fails.** Run: `bash tests/install.test.sh`. Expected: FAIL lines for the changed usage line and the three new cases.
- [ ] **Step 3: Implement** in `install.sh`: `--cli-only` sets `mode=cli`, `--plugin-only` sets `mode=plugin`; a second different mode flag is `usage "--cli-only and --plugin-only cannot be used together"`; `--scope` sets `scope_given=1`, and after parsing `[ "$mode" != cli ] || [ "$scope_given" != 1 ] || usage "--cli-only takes no --scope"`. Set `want_cli`/`want_plugins` from `mode`. The help text describes both modes, the files the CLI half writes and where, the `SHA256SUMS` check, `CODEO_HOME` under ENVIRONMENT (`the directory the six helper scripts are installed in (default: $HOME/codeo)`), and the exit codes unchanged. Behaviour is otherwise unchanged in this task: `main` still runs only the plugin half.
- [ ] **Step 4: Run to verify it passes.** Run: `bash tests/install.test.sh && bash tests/run.sh script-help`. Expected: `all cases passed` from the first, no FAIL lines from the second.
- [ ] **Step 5: Commit** `install.sh tests/install.test.sh tests/script-help.test.sh` as `feat(install): --cli-only and --plugin-only flags and help (#402)`.

**Proof of done:** `bash tests/install.test.sh && bash tests/run.sh script-help` exits 0.

### Task 2: A scratch release for the tests

**Files:**
- Modify: `tests/install.test.sh` (`in_setup`, new `in_release`)

**Interfaces:**
- Produces: `in_release <tag> [options]`, called after `in_setup`: writes `$STUB_DIR/release/<tag>/<repo-path>` for the twelve paths (`.devcontainer/codeo`, `.devcontainer/codeo-container.sh`, `.devcontainer/codeo-host.sh`, `.devcontainer/codeo-track.sh`, `.devcontainer/codeo-serve.sh`, `.devcontainer/codeo-pool.sh`, `.sbx/codeo-sandbox.sh`, `.devcontainer/codeo.1`, `install.sh`) and a correct `SHA256SUMS` over the nine (hashes by `sha256sum` or `shasum -a 256`), and appends `<tag>` to `$STUB_DIR/tags` as `x<TAB>refs/tags/<tag>`. The fake `codeo` is a bash script containing the line `CODEO_VERSION=<tag without v>` whose `completion bash` prints `# bash completion for codeo <ver>` and `completion zsh` prints `#compdef codeo`. Helpers are `#!/usr/bin/env bash` plus a comment naming the file and tag. The man page starts `.TH CODEO 1`. Options: `--no-sums` (no `SHA256SUMS`), `--omit <repo-path>` (file absent, still listed in the sums), `--bad-hash <repo-path>` (sums list a wrong hash for it).
- Produces: stub `curl` on the scratch `PATH`. It takes `-o <dest>`, `-w '%{http_code}'`, `--connect-timeout`, `--max-time`, `-f`, `-s`, `-S`, `-L` and one URL; maps `https://raw.githubusercontent.com/kbajpai/codeo/<tag>/<path>` to `$STUB_DIR/release/<tag>/<path>`; an absent file is HTTP 404 (with `-f` curl exit 22, otherwise the code is printed for `-w` and the exit is 0); the file `$STUB_DIR/curl-http` holding `<path-suffix> <code>` makes that path answer that code; `$STUB_DIR/curl-exit` holding `<path-suffix> <n>` makes it exit `n` writing nothing; every call is appended to `$STUB_DIR/curl-calls`.
- `in_setup` also links `cmp`, `chmod`, `ln`, `readlink`, `touch`, `stat`, `sha256sum` and `shasum` (whichever exist) into the scratch `bin/`.

- [ ] **Step 1: Write the failing test** `t_fixture_serves_a_release`: `in_setup fixture; in_release v1.1.1`; run the stub through `PATH="$in_dir/bin" curl -fsSL -o "$in_dir/x" https://raw.githubusercontent.com/kbajpai/codeo/v1.1.1/.devcontainer/codeo`, assert it exits 0 and `$in_dir/x` starts with `#!`; `… /v9.9.9/install.sh` exits 22; with `curl-http` holding `SHA256SUMS 500` and `-sSL -w '%{http_code}'` the printed code is `500`; `sha256sum -c`-style check (`cd "$STUB_DIR/release/v1.1.1" && sha256sum -c SHA256SUMS`, or `shasum -a 256 -c`) passes for the nine files.
- [ ] **Step 2: Run to verify it fails.** Run: `bash tests/install.test.sh`. Expected: `FAIL t_fixture_serves_a_release` (`in_release: command not found`).
- [ ] **Step 3: Implement** the stub and `in_release` as specified above, inside `tests/install.test.sh`, and add the case to the array.
- [ ] **Step 4: Run to verify it passes.** Run: `bash tests/install.test.sh`. Expected: `all cases passed`.
- [ ] **Step 5: Commit** `tests/install.test.sh` as `test(install): a scratch release and a curl stub (#402)`.

**Proof of done:** `bash tests/install.test.sh` exits 0 with `all cases passed`.

### Task 3: `--cli-only`: stage, verify, install

**Files:**
- Modify: `install.sh`
- Test: `tests/install.test.sh`

**Interfaces:**
- Consumes: `want_cli`, `mode` (Task 1); `in_release` and the `curl` stub (Task 2); `resolve_release`, `say`, `die`, `tag` (existing).
- Produces: `cli_home` (prints the runtime directory, dies on the git-checkout rule), `cli_curl <args…>` (curl with the timeouts, from `/dev/null` stdin), `cli_fetch_sums <stage>` (returns 0 when loaded, 1 on 404, dies otherwise), `cli_verify <repo-path> <file>`, `cli_stage <stage>` (downloads and verifies the twelve files into `<stage>/<name>`), `install_cli` (stage, then place), and the global `cli_changed` (0 or 1) and `cli_version`.
- `main` calls `install_cli` when `want_cli` is 1, after `resolve_release` and before the plugin half.

- [ ] **Step 1: Write the failing tests.** `t_cli_only_installs_without_claude_or_jq`: `in_setup`, `in_release v1.1.1`, `in_hide claude jq`, `in_run --cli-only`; exit 0; `$in_dir/home/.local/bin/codeo` is executable and equals the release's `codeo`; `$in_dir/home/.local/share/man/man1/codeo.1` exists; the six helpers exist under `$in_dir/home/codeo/` and are executable; `.sbx/codeo-sandbox.sh` is installed as `codeo-sandbox.sh`; stdout has `install: release v1.1.1`, a `wrote` line for each of the eight paths and no `claude` call (`$STUB_DIR/calls` empty), stderr empty. `t_cli_sums_mismatch_changes_nothing`: for `--bad-hash` on `.devcontainer/codeo-pool.sh` and again on `.devcontainer/codeo.1`, with `home/.local/bin/codeo` pre-created with the text `old`, exit 1, stderr `install: <path> does not match SHA256SUMS; nothing changed`, `codeo` still reads `old`, and `home/codeo` and `home/.local/share` do not exist. `t_cli_sums_unlisted_file_refused` (a file the sums omit). `t_cli_sums_404_notes_and_goes_on` (`--no-sums`: exit 0, stderr `install: this release publishes no SHA256SUMS; the downloads were not verified`, files installed). `t_cli_sums_other_failures_refuse`: `curl-http` `SHA256SUMS 500` gives `could not fetch SHA256SUMS: HTTP 500; nothing changed`, `curl-exit` `SHA256SUMS 28` gives `…: timed out; nothing changed`, `curl-exit` `SHA256SUMS 6` gives `…: curl exit 6; nothing changed`, each exit 1 with nothing written. `t_cli_no_hash_tool_refused` (`in_hide sha256sum shasum`: `neither sha256sum nor shasum is installed; nothing changed`; with `--no-sums` the run goes on). `t_cli_missing_required_file_refused` (`--omit .devcontainer/codeo-host.sh`, sums listing it: exit 1, nothing written). `t_cli_old_release_skips_serve_and_pool` (`--omit` both optional files and the man page, not in the sums: exit 0, three `is not in v1.1.1; skipped` notes, other files installed). `t_cli_version_applies` (`--version v1.0.13` fetches from `…/v1.0.13/…`, `$STUB_DIR/curl-calls` has no `/main/`). `t_cli_home_is_git_checkout_refused` (`mkdir -p home/codeo/.git`: exit 1, the Global Constraints message, nothing written; with `CODEO_HOME=$in_dir/elsewhere` passed through `in_run`'s environment it installs there). Add a pass-through of `CODEO_HOME` to `in_run`, like `CODEO_TEST_BASH_VERSION`. A release with one fake `codeo` whose `CODEO_VERSION=` is `1.1.1` and the summary line `install: done - codeo command v1.1.1`.
- [ ] **Step 2: Run to verify it fails.** Run: `bash tests/install.test.sh`. Expected: the new cases FAIL (`--cli-only` does nothing yet).
- [ ] **Step 3: Implement** the functions above in `install.sh`. Approach: a `mktemp -d` stage directory removed by a trap; for each of the twelve paths `cli_curl -o "$stage/<name>" "$raw/$tag/<path>"`, HTTP 404 detected with `-w '%{http_code}'` as `cmd_update`'s `upd_fetch_opt` does; verify every file before the first write (hash via `sha256sum` or `shasum -a 256`, looked up in the sums by exact path, accepting `hash  path`, `hash *path` and CRLF); then, for each destination, write a temporary file in the destination's own directory with `mktemp "$dir/.<name>.XXXXXX"`, `chmod`, and `mv -f` all of them in one loop after every temporary file exists. `mkdir -p` the destination directories. Say `install: wrote <path>` per file. `cli_version` comes from the staged `codeo`'s `CODEO_VERSION=` line. Print `install: done - codeo command v<ver>` (or `nothing changed`, Task 4) for a `--cli-only` run. Bash 3.2 syntax is only required before the prerequisite check, so the CLI half may use bash 4 features. The prerequisite check for `--cli-only` (Task 5 finishes the others): `git`, `curl`, `cmp` and bash; no `jq`, `gh` or `claude`.
- [ ] **Step 4: Run to verify it passes.** Run: `bash tests/install.test.sh`. Expected: `all cases passed`.
- [ ] **Step 5: Commit** `install.sh tests/install.test.sh` as `feat(install): install the codeo command, man page and helpers, verified (#402)`.

**Proof of done:** `bash tests/install.test.sh` exits 0 with `all cases passed`.

### Task 4: Completions, idempotence, symlinks, hints

**Files:**
- Modify: `install.sh`
- Test: `tests/install.test.sh`

**Interfaces:**
- Consumes: `install_cli`, `cli_stage`, `cli_changed` (Task 3).
- Produces: `cli_completions <stage>` (generates `<stage>/completion.bash` and `<stage>/completion.zsh` by running the staged `codeo` with `CODEO_NO_MAN_PAGE=1 completion <shell>`; a result that is empty or does not start with `#` is a note and skipped), `cli_hints` (prints the PATH and set-up lines).
- `cli_completions` runs during staging, so the completions are installed in the same rename loop; the destination list gains `~/.local/share/bash-completion/completions/codeo` and `~/.local/share/zsh/site-functions/_codeo` (ten files, nine written for a release without `codeo.1`).

- [ ] **Step 1: Write the failing tests.** `t_cli_completions_written` (both files exist, the bash one starts `# bash completion for codeo 1.1.1`, the zsh one `#compdef codeo`, `wrote` lines for both). `t_cli_completion_failure_is_a_note` (a release whose `codeo completion zsh` exits 1: exit 0, stderr `install: the zsh completion was not written: …`, the bash one still written). `t_cli_rerun_is_a_noop`: run twice; the second run exits 0, prints `install: nothing changed - codeo command v1.1.1`, no `wrote` line, and `stat` times (mtime in seconds via `stat -c %Y` or `stat -f %m`, whichever the scratch `PATH` has) of all ten files are the same. `t_cli_different_file_is_replaced` (`codeo` holding `old` becomes the release's; the other nine untouched files keep their mtimes). `t_cli_executable_bit_restored` (an identical but non-executable `codeo` is rewritten). `t_cli_symlink_is_replaced`: `home/.local/bin/codeo` a symbolic link to a file with bytes identical to the release's `codeo`; after the run `~/.local/bin/codeo` is a regular file (`[[ ! -L … ]]`), the link's old target file is unchanged, stdout has a note `install: <path> was a symbolic link to <target>; replaced by a regular file`, and the exit is 0. `t_cli_path_hint`: with `~/.local/bin` not in `PATH` stdout has the two PATH hint lines and the set-up line; with `PATH` including `$in_dir/home/.local/bin` (passed through) the PATH lines are absent; a no-op re-run prints the PATH hint only when it applies and not the set-up line; no file under `home` other than the ten and their directories exists (`find "$in_dir/home" -type f`), so no profile was written.
- [ ] **Step 2: Run to verify it fails.** Run: `bash tests/install.test.sh`. Expected: the new cases FAIL.
- [ ] **Step 3: Implement** `cli_completions`, the `-L` check before `cmp -s` in the per-file placement (replace and note when `-L`; skip when regular, `cmp` equal and, for scripts, `-x`), the `cli_changed` counter driving `done` or `nothing changed`, and `cli_hints`. A write to a destination that fails (read-only directory) dies with `install: could not write <path>`; the temporary files already created in other directories are removed by the trap.
- [ ] **Step 4: Run to verify it passes.** Run: `bash tests/install.test.sh`. Expected: `all cases passed`.
- [ ] **Step 5: Commit** `install.sh tests/install.test.sh` as `feat(install): completions, idempotent re-runs, symlink replace, path hints (#402)`.

**Proof of done:** `bash tests/install.test.sh` exits 0 with `all cases passed`.

### Task 5: The default mode, the prerequisite matrix and `--plugin-only`

**Files:**
- Modify: `install.sh` (the prerequisite check, `main`, `summary`)
- Test: `tests/install.test.sh`

**Interfaces:**
- Consumes: everything above. Produces: `install_plugins` (the existing `ensure_superpowers`, `ensure_codeo`, plugin summary), `plugins_changed` (replacing the plugin half's use of `changed`), the mode-dependent prerequisite check described under Global Constraints.
- `in_run` gains a variable `in_mode` (default `--plugin-only`, set to the empty string by a case that wants the default mode); `in_run` passes it before the case's own arguments. Every existing case keeps its assertions and runs under `--plugin-only`, so none of them needs a release fixture or a `curl`.

- [ ] **Step 1: Write the failing tests.** `t_default_installs_cli_and_plugins` (`in_mode=''`, `in_release v1.1.1`: exit 0; the CLI files exist; `$STUB_DIR/calls` shows the superpowers and `codeo@codeo` installs with the marketplace added at `kbajpai/codeo@v1.1.1`; the release line appears once; the final line is `install: done - codeo command v1.1.1, codeo v1.1.1, user scope, superpowers 7.0.2`). `t_default_without_claude_skips_plugins` (`in_hide claude`: exit 0, CLI installed, stdout contains the skip note exactly once, no claude call). `t_default_without_claude_needs_neither_jq_nor_gh` (`in_hide claude jq gh`: exit 0). `t_default_with_claude_missing_a_tool_stops` (for each of `jq`, `gh`, `git` hidden alone and for `jq gh` together: exit 1, stderr names every hidden tool as `install: <tool> is not installed` and ends with the closing line from Global Constraints, `~/.local` and `~/codeo` do not exist, `$STUB_DIR/calls` and `curl-calls` empty; `git` hidden is stopped in every mode). `t_cli_only_needs_curl_and_git` (`in_hide curl`: exit 1 names curl; `in_hide git`: names git; `in_hide cmp`: names cmp). `t_plugin_only_writes_nothing_else`: `--plugin-only` with `in_hide curl cmp sha256sum shasum` and `home/codeo/.git` created: exit 0, `home/.local` and `home/codeo/*` untouched (`find "$in_dir/home" -newer` the marker or a before/after file list), `curl-calls` empty. `t_cli_version_matches_plugin_version` (`--version v1.0.13` in default mode: curl URLs and the marketplace add both name `v1.0.13`). `t_plugin_failure_keeps_cli` (`install-fail-codeo` file: exit 1, CLI files present, error line from claude as today). `t_default_rerun_is_a_noop` (second run: `install: nothing changed - codeo command v1.1.1, codeo v1.1.1, user scope, superpowers 7.0.2`, exit 0, no restart line). `t_default_with_project_scope` (`--scope project` in a git repo: plugins at project scope, CLI under `home`).
- [ ] **Step 2: Run to verify it fails.** Run: `bash tests/install.test.sh`. Expected: the new cases FAIL; the existing ones pass.
- [ ] **Step 3: Implement.** Restructure the prerequisite check, still bash-3.2-syntax only: after parse, `need_plugins=$want_plugins`; in mode `all`, `command -v claude` decides: absent sets `want_plugins=0` and a `skip_note=1` printed after `release …`. Required tools: bash always; `git` always; `curl`, `cmp` and (`sha256sum` or `shasum`) when `want_cli`; `jq` and `gh` and `claude` when `want_plugins` in modes `all` (claude present) or `plugin`. The closing line is the new one for mode `all` and the existing one otherwise. `main` is `enter_project` (only when `want_plugins`), `resolve_release`, skip note, `install_cli`, `install_plugins`, `summary`. `--plugin-only` never calls `cli_home`.
- [ ] **Step 4: Run to verify it passes.** Run: `bash tests/install.test.sh && bash tests/run.sh install script-help shellcheck`. Expected: `all cases passed` and no FAIL lines.
- [ ] **Step 5: Commit** `install.sh tests/install.test.sh` as `feat(install): one command installs the host command and the plugins (#402)`.

**Proof of done:** `bash tests/install.test.sh && bash tests/run.sh install script-help shellcheck` exits 0.

### Task 6: Documentation and changelog

**Files:**
- Modify: `docs/quickstart.md`, `docs/installing.md`, `docs/updating.md`, `docs/home-checkout.md`, `README.md`, `.devcontainer/README.md`
- Create: `changelog.d/402.md`
- Test: `tests/install.test.sh` (the `t_readme_*` cases), `tests/run.sh`

**Interfaces:** documents the behaviour Tasks 1-5 produce; names no new option.

- [ ] **Step 1: Write the failing tests.** `t_quickstart_has_one_install_command`: `docs/quickstart.md` step 3 contains `install.sh | bash` and no `-o ~/.local/bin/codeo`; `t_installing_documents_the_modes`: `docs/installing.md` mentions `--cli-only`, `--plugin-only`, `SHA256SUMS`, `CODEO_HOME` and no longer says that `install.sh` installs "the two plugins and not the `codeo` host command"; `t_devcontainer_readme_install_uses_installer` (the one-liner in `.devcontainer/README.md` is gone). Existing `t_readme_*` cases keep passing (the README's one `curl … install.sh | bash` block stays the single quick-start command; the README names only real options).
- [ ] **Step 2: Run to verify it fails.** Run: `bash tests/install.test.sh`. Expected: the three new cases FAIL.
- [ ] **Step 3: Write the documentation.**
  - `docs/quickstart.md` step 3: replace the long one-liner with `curl -fsSL https://raw.githubusercontent.com/kbajpai/codeo/main/install.sh | bash -s -- --cli-only`, explain in two sentences that it installs the command, man page, completions and helper scripts, verified against the release's `SHA256SUMS`, needs no `claude` or `jq`, and that a host which also runs `claude` runs it without `--cli-only` to get the plugins in the same run. Keep the heading `## 3. Install the codeo command` (the hint links to its anchor), the PATH, MANPATH, bash-completion and zsh `fpath` paragraphs, and the `codeo --version` / `man codeo` check. The "When `claude` runs on the host" fallback (line 168 onward) drops its separate `install.sh` line in favour of one sentence: run the same command without `--cli-only`.
  - `docs/installing.md`: requirements say `jq`, `git`, `gh` and `claude` are needed only for the plugin half; the walk-through shows the new default run and the `nothing changed` re-run (Mermaid flowchart of the modes, copied from this plan's architecture diagram), the options section documents `--cli-only`, `--plugin-only`, `CODEO_HOME`, the files written and their locations, the `SHA256SUMS` behaviour (404 note, any other failure refused, nothing changed on a refusal) and the exit codes; the sentence at line 54 that `install.sh` does not install the host command is removed; the trust table row for the installer names the sums check and that it proves integrity, not publisher, as `codeo update`'s row does.
  - `docs/updating.md` lines 7 and 225: `install.sh` moves the host command as well as the plugins; `codeo update` still moves the host command and helpers only (#406 tracks the rest).
  - `docs/home-checkout.md` lines 17 and 25, `README.md` line 32 and `.devcontainer/README.md` line 252: `install.sh` is the install command; the `.devcontainer/README.md` section *Installing the `codeo` command* keeps its explanation of what the command, helpers and `codeo update` do and replaces only the `curl` one-liner.
  - `changelog.d/402.md` in the shape of `changelog.d/391.md`: the three header lines (`Config schema: unchanged`, `Shared state: unchanged`, `Safe to bump mid-workflow: yes`), a blank line, then one bullet ending `(#402)` per user-visible change: the default install of the host command, `--cli-only`, `--plugin-only`, the verification and `CODEO_HOME`.
- [ ] **Step 4: Run to verify it passes.** Run: `bash tests/install.test.sh && bash tests/run.sh`. Expected: `all cases passed` from the first and a clean full-suite run from the second (exit 0).
- [ ] **Step 5: Commit** the documentation, `changelog.d/402.md` and `tests/install.test.sh` as `docs(install): install.sh is the single install command (#402)`.

**Proof of done:** `bash tests/run.sh` exits 0, and `grep -c 'raw.githubusercontent.com/kbajpai/codeo/main/.devcontainer/codeo ' docs/quickstart.md .devcontainer/README.md` prints `0` for both files.

## Self-review

- **Coverage of the seven acceptance criteria:** 1 → Tasks 3-5 (`t_default_installs_cli_and_plugins`); 2 → Task 3; 3 → Task 5; 4 → Task 5 (`t_plugin_only_writes_nothing_else`); 5 → Task 3; 6 → Tasks 4-5; 7 → Task 6. The engineer's four additions: `--plugin-only` skips the runtime-directory check and `--help` lists `CODEO_HOME` (Tasks 1, 5), the `-L` check before `cmp` (Task 4), missing `jq`/`gh` does not block a no-`claude` run (Task 5), 404 helpers skipped with a note (Task 3).
- **Documentation moved:** the six pages in Task 6. No wiki module is configured, so there are no wiki pages.
- **Consistent names:** `want_cli`, `want_plugins`, `mode`, `scope_given`, `cli_changed`, `cli_version`, `plugins_changed`, `in_mode`, `in_release` are defined where first produced and used unchanged after.
