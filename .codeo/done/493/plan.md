# Issue #493 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/493 |
| Branch | `fix/493-fix-three-behaviour-defects-left` |
| Owner | kbajpai |
| Updated | 2026-12-20 |

## Where this stands

Q1 and Q2 are answered (watch re-reads settings every cycle; a symlinked `gate.json` is refused). The engineer also confirmed the `## Notes` defaults, with one condition: the allowed-value check stays on the read path (`get`, `show`) so `set` and `unset` can still repair a hand-edited invalid value. The draft plan is at `.codeo/493/plan-draft.md`, awaiting approval.

## Questions

### Q1 — Should a running `codeo gate watch` pick up a changed mode, or should the docs say to restart it?

**Why it matters:** the first is a code change in `cmd_watch` with tests in `tests/gate.test.sh`; the second is two sentences in `docs/gate.md` and no code. Today `watch` resolves its settings once in `main` and every cycle inherits them.
**Options:**
- **(a) re-read every cycle (recommended).** Each cycle resolves the settings again before it looks at the queue, so `macHost`, `macMode` and `prReview` are picked up too. When the effective mode is no longer `local`, or a setting has become invalid, `watch` prints the same refusal a fresh `watch` would and exits 2; it does not go on merging in the mode the person left. A run already in flight finishes with the settings it started with. The docs say this.
- **(b) re-read every cycle, but idle instead of exiting.** As (a), except that with the mode no longer `local` `watch` prints one line, naps and checks again each interval, so `config set mode local` resumes it without a restart. A forgotten watcher then stays alive indefinitely.
- **(c) document only.** `docs/gate.md` says a running `watch` keeps the settings it started with and must be restarted after `config set|unset` or a `.codeo/config.json` edit. No code, no test.

**Answer:**
(a) — re-read settings every cycle in watch and exit 2 with the usual refusal once the effective mode is no longer local (and update docs/gate.md to match). _(Relayed by the engineer in the conversation on 2026-12-20, copied verbatim.)_

### Q2 — When `gate.json` is a symbolic link, should `config set` / `config unset` refuse, or write through the link?

**Why it matters:** today the temp-file-and-rename write replaces the link with a regular file. Refusing is one check before the write; following means resolving the link and doing the atomic write in the target's directory, which needs a `readlink` loop that also works where `readlink -f` does not exist. Reading (`config get`, `config show`, every gate command) follows the link either way.
**Options:**
- **(a) refuse (recommended).** `set` and `unset` exit 2 with `codeo gate: user settings <file> is a symbolic link (to <target>); edit the target, or remove the link`, and change nothing. Small, the same on Linux and macOS, never surprising.
- **(b) write through.** The link stays and its target is rewritten atomically (a temp file beside the target). Kinder to someone who keeps the file in a dotfiles repository; a dangling link or a chain of links needs its own handling and tests.

**Answer:**
(a) — refuse config set and config unset on a symlinked gate.json with a message naming the link and its target. (Check -L before -e in gate_user_unset so a dangling symlink is refused too.) _(Relayed by the engineer in the conversation on 2026-12-20, copied verbatim.)_

## Notes

Decided here, my call unless you object (none of these changes the task list's shape):

- **Relative `XDG_CONFIG_HOME`.** `gate_user_file` treats a value that does not start with `/` like an unset one and falls back to `$HOME/.config`, as the XDG Base Directory spec says. With `HOME` empty as well it returns 1, as now.
- **Naming the user file (defect 2).** The allowed-value check moves into the user layer's read (`_gate_user_value`), so `config get`, `config show` and every gate command report `codeo gate: user settings <file>: gate.mode must be "github" or "local", not "bogus"` and exit 2. `doctor` already prints whatever `gate.sh config get mode` refuses with, so its `gate` row names the file with no second code path. `config unset <key>` still repairs it. The same applies to `macMode`, `prReview` and `macHost`.
- **Directory permissions.** The docs change, not the code: `codeo/` is created `0700` when it does not exist, and an existing directory's mode is left as it is. The file is `0600` either way; changing the mode of a directory the person already has is not this command's business.
- **One pull request.** The three defects share `lib/gate-user.sh`, `docs/gate.md` and `tests/gate-user.test.sh`.
- **Other workflows in flight** (#342, #362, #499): none touches `lib/gate-user.sh`, `scripts/gate.sh`, `scripts/doctor.sh`, `docs/gate.md` or the gate and doctor tests. #499 changes `.devcontainer/README.md`; this plan leaves that file alone (its `codeo gate` row stays true), so no overlap question is raised.
- No invariants document, no shared environment and no `wiki` module are configured. The lock's `host` is `container`, and no task needs the engineer's own host.

- Engineer's condition on the defaults (2026-12-20, conversation): the allowed-value check lives only on the read path (`get`, `show`), never in `set`/`unset`, so a hand-edited invalid value stays repairable with `config unset` or `config set`.

## Outcome

**Plan:** `docs/plans/2026-12-20-per-user-gate-settings-fixes-493.md` (approved by the engineer 2026-12-20; left unstaged for review). **Shape:** an executable plan under `docs/plans/` with five checkbox tasks; no separate reference doc, `docs/gate.md` is the user-facing reference.

**Decisions.** Q1: `watch` re-reads its settings every cycle and exits 2 with the usual refusal once the effective mode is no longer `local` (rejected: idle and resume; document a restart only). Q2: `config set`/`unset` refuse a symlinked `gate.json`, `-L` tested before `-e` so a dangling link is refused (rejected: write through the link). A relative `XDG_CONFIG_HOME` is ignored (fall back to `$HOME/.config`). The allowed-value check lives on the read path only (`get`, `show`, so the gate and `doctor` name the user file), never in `set`/`unset`, so a bad value stays repairable. The directory-permission fix is in the docs (`0700` only when `codeo/` is newly created).

**Behaviour change flagged:** `config get` on a stored bad value goes from printing it (exit 0) to exit 2 with `user settings <file>: …`; `t_config_unset_repairs_a_bad_value` is updated in Task 3.

**Documentation the plan changes:** `docs/gate.md` (per-user section, command table, `watch` row), `changelog.d/493.md`. `.devcontainer/README.md` stays as it is (in #499's footprint, still true). No wiki module, invariants document or shared environment is configured.

**Intake questions resolved:** none (init left none open). No `/codeo:issue` filed; the `agy` cue was not given. The `engineering:*` skills were not needed (no new component or technology choice).

### Footprint

```
files:      lib/gate-user.sh, scripts/gate.sh, tests/gate-user.test.sh, tests/gate.test.sh, tests/doctor-3.test.sh, docs/gate.md, changelog.d/493.md, docs/plans/2026-12-20-per-user-gate-settings-fixes-493.md
wiki:       none
exclusive:  none
sequenced:  none
```


## Log

- 2026-12-20 — Q1-Q2 raised · cost: codeo 1.4.0 · 1m · fable-5-2 94k in + 713k cached / 7k out · time: model 1m14s · tools 0m13s · network 0m00s · engineer 0m00s · idle 0m00s · wall 1m27s · on linux-x86_64
- 2026-12-20 — answers read, draft written to plan-draft.md, awaiting approval · cost: codeo 1.4.0 · 5m · fable-5-2 97k in + 827k cached / 8k out · sonnet-5-5 111k in + 515k cached / 14k out · time: model 2m53s · tools 0m13s · network 0m04s · engineer 1m39s · idle 0m00s · wall 4m49s · on linux-x86_64
- 2026-12-20 — planned: docs/plans/2026-12-20-per-user-gate-settings-fixes-493.md · cost: codeo 1.4.0 · 6m · fable-5-2 97k in + 827k cached / 8k out · sonnet-5-5 121k in + 924k cached / 17k out · time: model 3m13s · tools 0m13s · network 0m18s · engineer 2m10s · idle 0m00s · wall 5m54s · on linux-x86_64
