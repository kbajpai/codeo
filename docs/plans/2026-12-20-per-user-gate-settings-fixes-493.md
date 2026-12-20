# Per-user gate settings: four behaviour fixes Implementation Plan (#493)

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** The per-user gate layer (`${XDG_CONFIG_HOME:-$HOME/.config}/codeo/gate.json`, added by #489) never writes inside a checkout, never silently replaces a symlink, names itself when its own value is bad, and a running `codeo gate watch` follows a change of the effective settings instead of keeping the mode the person just left.

**Architecture:** All four fixes are small and local. `gate_user_file` ignores a relative `XDG_CONFIG_HOME` (XDG Base Directory spec). `gate_user_set` and `gate_user_unset` refuse a symbolic `gate.json` before anything else. The allowed-value check moves into the read path, `_gate_user_value`, so `get`, `show`, every gate command and (through `gate.sh config get mode`) `doctor` report `user settings <file>: gate.mode must be …`; `set`/`unset` never go through that path, so a hand-edited bad value stays repairable. `cmd_watch` calls `gate_settings`, `gate_require_local` and `gate_prereqs` at the top of every cycle, so a changed mode ends the loop with exit 2 and the usual refusal. `docs/gate.md` and a changelog fragment describe it.

**Tech Stack:** bash 4.3+, `jq`, the project's `tests/*.test.sh` harness (`bash tests/run.sh <pattern>`, the `shell` suite), shellcheck at the pinned version.

**Spec:** the decisions in `.codeo/493/plan.md` (Q1 and Q2, answered by the engineer, and the `## Notes` defaults); no separate reference doc, the user-facing reference is `docs/gate.md` (Task 5).

## Decisions

| Question | Decision | Rejected |
|---|---|---|
| Q1 — a running `watch` after a mode change | Re-read the settings every cycle; the effective mode no longer `local` (or a setting now invalid) ends `watch` with exit 2 and the same refusal a fresh `watch` prints. A run in flight finishes with the settings it started with. | Idle and resume (a forgotten watcher stays alive); document a restart only (leaves a gatekeeper merging in the mode the person left). |
| Q2 — symlinked `gate.json` | `config set` and `config unset` refuse, exit 2, naming the link and its target; `-L` is tested before `-e`, so a dangling link is refused too. Reads follow the link. | Write through the link (readlink loop, dangling and chained links, more tests). |
| Relative `XDG_CONFIG_HOME` | Treated as unset: fall back to `$HOME/.config`. | Refuse with an error (the spec says ignore). |
| Bad hand-edited value | Checked on the read path only. | Checking in `set`/`unset` (it would block the repair). |
| Directory permissions | The docs state the real rule: `codeo/` is created `0700` when it does not exist, an existing directory is left as it is. | `chmod` an existing directory (not this command's business). |

## Global Constraints

No invariants document is configured for this project, so there is no invariant check; the constraints below are the project's own.

- Which keys are per-user (`mode`, `macHost`, `macMode`, `prReview`) and the layering order are unchanged (issue, out of scope). `queueLabel` stays repository-wide.
- Existing messages keep their exact wording except where this plan says otherwise: a bad user value now reads `codeo gate: user settings <file>: <old text>`, and the old text is unchanged inside it. A bad *repository* value is reported exactly as before.
- `config get` of a stored value that is not allowed (`"mode":"bogus"`) changes from "prints it, exit 0" to "exit 2 with the message above". `config unset <key>` and `config set <key> <valid>` still repair it. `t_config_unset_repairs_a_bad_value` is updated for this (Task 3).
- `watch` re-resolves settings in the parent shell, never in the cycle's subshell, so the refusal ends the loop (exit 2) instead of being read as a failed cycle that naps. No other subcommand changes.
- No new environment variables, no new config keys: `tests/env-docs.test.sh` needs no entry.
- Every test isolates the user file: `tests/run.sh` and `gate-lib.sh` already export a scratch `XDG_CONFIG_HOME`; Task 1's test sets `HOME` explicitly as well.
- **Documentation:** `docs/gate.md` is the only page whose statements change (Task 5). `.devcontainer/README.md`'s `codeo gate` row stays true and is deliberately not edited (it is in #499's footprint). Nothing under `docs/` mentions `gate.json` elsewhere, and the `wiki` module is not enabled. `changelog.d/493.md` is written in Task 5.
- **Order:** every task is proved by the `shell` suite in the issue's own checkout. There is no shared environment, so no task carries `Needs lease:`, and no task runs on the engineer's own host (the lock's host is `container`).
- Tasks 1–4 each touch `lib/gate-user.sh` or `scripts/gate.sh` and their test file; do them in order, the later tests assume the earlier behaviour.

## File Structure

| File | Change |
|---|---|
| `lib/gate-user.sh` | `gate_user_file` (absolute `XDG_CONFIG_HOME` only); `_gate_user_refuse_link` used by `gate_user_set`/`gate_user_unset`; `_gate_user_value` validates; header comment |
| `scripts/gate.sh` | `cmd_watch` re-resolves settings each cycle; header comment line for the user file |
| `tests/gate-user.test.sh` | new cases for Tasks 1–3; `t_config_unset_repairs_a_bad_value` updated |
| `tests/gate.test.sh` | new watch cases (Task 4) |
| `tests/doctor-3.test.sh` | one case: a bad user value names the user file in the `gate` row (Task 3) |
| `docs/gate.md` | Task 5 |
| `changelog.d/493.md` | Task 5 |

```mermaid
flowchart TD
    A[cmd_watch starts] --> B[gate_settings, gate_require_local, gate_prereqs]
    B -- mode not local or setting invalid --> X[exit 2 with the usual refusal]
    B -- ok --> C[run cmd_next in a subshell with these settings]
    C --> D{idle, or an exit that naps?}
    D -- yes --> E[sleep the interval]
    D -- no --> B
    E --> B
```

---

### Task 1: Ignore a relative `XDG_CONFIG_HOME`

**Files:** Modify `lib/gate-user.sh` (`gate_user_file`); Test `tests/gate-user.test.sh`.

- [ ] **Step 1: Write the failing test** `t_a_relative_xdg_config_home_is_ignored` in `tests/gate-user.test.sh` (and add it to the case list at the bottom). In a `gate_setup '{"mode":"github"}'` world, run `HOME=$scratch/home XDG_CONFIG_HOME=rel gate_run config set mode local`; assert rc 0, `[[ ! -e $work/rel ]]`, `$scratch/home/.config/codeo/gate.json` exists and `config get mode` under the same variables prints `local`. Second half: `XDG_CONFIG_HOME=` (empty) and `XDG_CONFIG_HOME=./x` behave the same, and `env -u HOME XDG_CONFIG_HOME=rel` fails with rc 2 and the existing "XDG_CONFIG_HOME and HOME are both unset" message (a relative value is no place either).
- [ ] **Step 2: Run it and see it fail.** Expected: `FAIL: … rel exists` (the file is created under `$work/rel`).
- [ ] **Step 3: Implement.** In `gate_user_file`, `[[ $base == /* ]] || base=` before the fallback, so a relative value takes the `$HOME/.config` branch. Update the header comment of `lib/gate-user.sh` ("a relative XDG_CONFIG_HOME is ignored, as the XDG spec says").
- [ ] **Step 4: Proof of done.** Run `bash tests/run.sh gate-user`; the output ends `all cases passed` for `gate-user.test.sh` and the runner exits 0.

### Task 2: Refuse a symlinked `gate.json` in `config set` and `config unset`

**Files:** Modify `lib/gate-user.sh`; Test `tests/gate-user.test.sh`.

- [ ] **Step 1: Write the failing tests.** `t_config_set_refuses_a_symlinked_user_file`: create `$scratch/target.json` holding `{"o/r":{"mode":"github"}}`, link `$(ufile l)` to it, record `readlink` and the target's checksum; `config set mode local` → rc 2, `err` contains the link's path, `is a symbolic link` and the target path; `[[ -L $(ufile l) ]]`, `readlink` unchanged, target unchanged. `t_config_unset_refuses_a_symlinked_user_file`: the same for `unset mode`. `t_a_dangling_symlink_is_refused_not_ignored`: link to a path that does not exist; `unset mode` → rc 2 (not 0), `set mode local` → rc 2, and no file appears at the target. `t_reads_follow_a_symlinked_user_file`: `config get mode` and `config show` through the link print `github`/`mode=github`, rc 0.
- [ ] **Step 2: Run them and see them fail.** Expected: `set` rc 0 and `[[ -L … ]]` false (the link became a regular file); the dangling `unset` rc 0.
- [ ] **Step 3: Implement.** Add `_gate_user_refuse_link` (uses `gu_file`): `if [[ -L $gu_file ]]; then echo "codeo gate: user settings $gu_file is a symbolic link (to $(readlink "$gu_file")); edit the target, or remove the link" >&2; return 2; fi`. Call it in `gate_user_set` and `gate_user_unset` right after `gu_file` is known and **before** `_gate_user_structure` (and so before unset's `[[ -e $gu_file ]] || return 0`). Plain `readlink` (no `-f`: macOS's lacks it).
- [ ] **Step 4: Proof of done.** `bash tests/run.sh gate-user` ends `all cases passed`, exit 0.

### Task 3: A bad user value names the user file; `set`/`unset` still repair it

**Files:** Modify `lib/gate-user.sh` (`_gate_user_value`); Test `tests/gate-user.test.sh`, `tests/doctor-3.test.sh`.

- [ ] **Step 1: Write the failing tests.**
  - Update `t_an_invalid_user_value_is_reported_like_a_repository_one` (line ~347): the `settings` message now also contains `user settings $(ufile x):` before `gate.mode must be "github" or "local", not "bogus"`; the `unset mode` repair half is unchanged and must still pass.
  - Update `t_config_unset_repairs_a_bad_value` (line ~160): `config get mode` on `"mode":"bogus"` is now rc 2 with the file's path in `err` (it printed `bogus`, rc 0); the repairs by `unset`, and by `config set mode local`, still exit 0 and leave valid JSON.
  - New `t_every_per_user_key_is_checked_on_read_and_names_the_file`: for `macMode=maybe`, `prReview=x`, `macHost=-oProxyCommand=x`, `mode=remote`, each of `get <key>`, `show` and `settings` exits 2 and names `$(ufile …)`; `set <key> <valid>` then repairs each.
  - In `tests/doctor-3.test.sh`: `doctor_gate_user_bad_value_names_the_user_file` — `gate_user '{"mode":"bogus"}'` then run doctor as the neighbouring `doctor_gate_user_*` cases do; the `gate` row is `fail` and contains the user file's path (`$work/xdg/codeo/gate.json`).
- [ ] **Step 2: Run them and see them fail.** Expected: the path is missing from `err`/the doctor row; `get` prints `bogus` with rc 0.
- [ ] **Step 3: Implement.** In `_gate_user_value`, after the string check and before printing: `v=$(jq -r …)`; `why=$(gate_check_value "$1" "$v") || { echo "codeo gate: user settings $gu_file: $why" >&2; return 2; }`; then print `$v`. Only `_gate_user_value` (so `get` and `show`) gains the check; `_gate_user_structure`, `gate_user_set` and `gate_user_unset` are untouched. No change to `scripts/doctor.sh`: its `gate` row prints what `gate.sh config get mode` refuses with. Update the `lib/gate-user.sh` header comment (get/show now judge the value).
- [ ] **Step 4: Proof of done.** `bash tests/run.sh gate-user` and `bash tests/run.sh doctor-3` both end `all cases passed`, exit 0.

### Task 4: `codeo gate watch` re-reads the settings every cycle

**Files:** Modify `scripts/gate.sh` (`cmd_watch`); Test `tests/gate.test.sh`.

- [ ] **Step 1: Write the failing tests** (next to `t_watch_*`, listed in the case list at the bottom). Use a purpose-written sleep stub (as `install_watch_sleep` does, logging to `$stubs/sleep.log`) that at its first call runs a mutation and at its third call sends TERM to its parent, so an unfixed `watch` ends by TERM, never hangs:
  - `t_watch_stops_with_exit_2_when_the_user_unsets_the_mode`: `gate_setup '{"mode":"github"}'`; `config set mode local` in the user layer; the stub's first call runs `config unset mode` (via `bash "$gate_bin" config unset mode` in `$work`); `gate_run watch --interval 5` → rc 2, `err` contains `gate.mode is "github"` and `watch`; the sleep log has exactly 1 line.
  - `t_watch_stops_with_exit_2_when_the_repository_mode_changes`: the repository `gate.mode` is `local`; the stub's first call rewrites `.codeo/config.json` to `gate.mode: "github"`; rc 2 as above.
  - `t_watch_follows_a_changed_setting_without_stopping`: the stub's first call changes the user `prReview` (or `macMode off→off`-neutral setting) and the run keeps going; `gate_run watch --interval 5` ends by the stub's TERM at call 3 with rc 0, and `settings` after it shows the new value. (Pins that only a mode that is no longer `local`, or an invalid setting, stops the loop.)
  - `t_watch_stops_with_exit_2_when_a_setting_becomes_invalid`: the stub's first call writes `"macMode":"maybe"` into the user file; rc 2, `err` names the user file (Task 3's message).
- [ ] **Step 2: Run them and see them fail.** Expected: rc 0 (ended by the stub's TERM after 3 sleeps), the sleep log has 3 lines.
- [ ] **Step 3: Implement.** In `cmd_watch`, move `gate_require_local "watch"` and `gate_prereqs` from before the loop to the first lines of the loop body, each preceded by `gate_settings`, so the three run in the parent shell before every cycle's subshell. `die` exits 2 there; no child is running at that point, and the `INT`/`TERM` trap is already installed. Add a comment saying why (the cycle's subshell cannot change the parent's settings, and a refusal inside it would only read as a failed cycle). A cycle already started finishes with the settings it began with.
- [ ] **Step 4: Proof of done.** `bash tests/run.sh gate` ends with `all cases passed` for `gate.test.sh`, `gate-user.test.sh` and `gate-mac.test.sh`, exit 0 (`t_watch_once_is_next`, `t_watch_sleeps_the_interval_when_idle`, `t_watch_stops_with_exit_0_on_term_after_cleanup` unchanged and green).

### Task 5: Documentation and changelog

**Files:** Modify `docs/gate.md`, the header comments of `scripts/gate.sh` and `lib/gate-user.sh` (if not already done); Create `changelog.d/493.md`.

- [ ] **Step 1: `docs/gate.md`, "Switching modes, per user"** (line ~80–86 and ~121). State: `XDG_CONFIG_HOME` is used only when it is an absolute path, otherwise `$HOME/.config` (so the file never lands inside a checkout); the file is `0600`; `codeo/` is created `0700` **when it does not exist**, an existing directory keeps its mode; `config set` and `config unset` refuse a `gate.json` that is a symbolic link (naming the link and its target) and change nothing, while reads follow it; a stored value that is not allowed (`"mode":"bogus"`) is reported by `get`, `show`, every gate command and `doctor` as `user settings <file>: gate.mode must be …`, and is repaired with `config unset <key>` or `config set <key> <valid>`. Update the sentence "A non-empty string that is not an allowed value is rejected like a bad repository value" to match.
- [ ] **Step 2: `docs/gate.md`, the command table** (line ~153). The `watch` row says it re-reads the settings (the user file and `.codeo/config.json`) before every cycle, and exits 2 with the usual refusal when the effective mode is no longer `local` or a setting is invalid, so `config unset mode` stops a running `watch` at its next cycle (within the interval, after a run in flight finishes); `config set mode local` again needs a new `watch`. Also add `config get` to the `config set|unset|show` row if it is missing, and add exit 2 to `watch`'s line in the exit-codes text if `watch` is listed there with only 0.
- [ ] **Step 3: `changelog.d/493.md`**, in the shape of `changelog.d/500.md` (`Config schema: 1 (unchanged)`, `Shared state: none`, `Safe to bump mid-workflow: yes`, then one bullet per behaviour change, each ending `(#493)`): a relative `XDG_CONFIG_HOME` is ignored; `config set`/`unset` refuse a symlinked `gate.json`; a bad user value names the user file and `config get` now refuses it; a running `gate watch` re-reads its settings each cycle and exits 2 when the mode is no longer `local`.
- [ ] **Step 4: Proof of done.** `bash tests/run.sh` (the whole `shell` suite) exits 0 and its summary lists no failure other than the known container-only `review.test.sh` case; `bash tests/run.sh docs` (the docs/link and changelog checks, whichever the runner's pattern matches) also exits 0. The documentation-only half has no test of its own: the suite's docs checks are its proof.

## Review Focus

- `t_config_unset_repairs_a_bad_value` changes meaning for `get` (rc 0 → rc 2); the repair half must not change.
- A dangling symlink: `unset` must exit 2, not 0 (`-L` before `-e`).
- `watch` must end with exit 2, not nap and retry, when the mode is no longer `local`.
- No new file appears under the checkout for any `XDG_CONFIG_HOME` value (`git status` is clean after Task 1's test).
