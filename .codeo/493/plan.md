# Issue #493 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/493 |
| Branch | `fix/493-fix-three-behaviour-defects-left` |
| Owner | kbajpai |
| Updated | 2026-12-20 |

## Where this stands

Code, docs and tests for the per-user gate layer are read. Two of the acceptance criteria are written as "either … or …", and each choice changes the tasks, so they are Q1 and Q2 below. Everything else is decided (see `## Notes`); drafting starts once both are answered.

## Questions

### Q1 — Should a running `codeo gate watch` pick up a changed mode, or should the docs say to restart it?

**Why it matters:** the first is a code change in `cmd_watch` with tests in `tests/gate.test.sh`; the second is two sentences in `docs/gate.md` and no code. Today `watch` resolves its settings once in `main` and every cycle inherits them.
**Options:**
- **(a) re-read every cycle (recommended).** Each cycle resolves the settings again before it looks at the queue, so `macHost`, `macMode` and `prReview` are picked up too. When the effective mode is no longer `local`, or a setting has become invalid, `watch` prints the same refusal a fresh `watch` would and exits 2; it does not go on merging in the mode the person left. A run already in flight finishes with the settings it started with. The docs say this.
- **(b) re-read every cycle, but idle instead of exiting.** As (a), except that with the mode no longer `local` `watch` prints one line, naps and checks again each interval, so `config set mode local` resumes it without a restart. A forgotten watcher then stays alive indefinitely.
- **(c) document only.** `docs/gate.md` says a running `watch` keeps the settings it started with and must be restarted after `config set|unset` or a `.codeo/config.json` edit. No code, no test.

**Answer:**

### Q2 — When `gate.json` is a symbolic link, should `config set` / `config unset` refuse, or write through the link?

**Why it matters:** today the temp-file-and-rename write replaces the link with a regular file. Refusing is one check before the write; following means resolving the link and doing the atomic write in the target's directory, which needs a `readlink` loop that also works where `readlink -f` does not exist. Reading (`config get`, `config show`, every gate command) follows the link either way.
**Options:**
- **(a) refuse (recommended).** `set` and `unset` exit 2 with `codeo gate: user settings <file> is a symbolic link (to <target>); edit the target, or remove the link`, and change nothing. Small, the same on Linux and macOS, never surprising.
- **(b) write through.** The link stays and its target is rewritten atomically (a temp file beside the target). Kinder to someone who keeps the file in a dotfiles repository; a dangling link or a chain of links needs its own handling and tests.

**Answer:**

## Notes

Decided here, my call unless you object (none of these changes the task list's shape):

- **Relative `XDG_CONFIG_HOME`.** `gate_user_file` treats a value that does not start with `/` like an unset one and falls back to `$HOME/.config`, as the XDG Base Directory spec says. With `HOME` empty as well it returns 1, as now.
- **Naming the user file (defect 2).** The allowed-value check moves into the user layer's read (`_gate_user_value`), so `config get`, `config show` and every gate command report `codeo gate: user settings <file>: gate.mode must be "github" or "local", not "bogus"` and exit 2. `doctor` already prints whatever `gate.sh config get mode` refuses with, so its `gate` row names the file with no second code path. `config unset <key>` still repairs it. The same applies to `macMode`, `prReview` and `macHost`.
- **Directory permissions.** The docs change, not the code: `codeo/` is created `0700` when it does not exist, and an existing directory's mode is left as it is. The file is `0600` either way; changing the mode of a directory the person already has is not this command's business.
- **One pull request.** The three defects share `lib/gate-user.sh`, `docs/gate.md` and `tests/gate-user.test.sh`.
- **Other workflows in flight** (#342, #362, #499): none touches `lib/gate-user.sh`, `scripts/gate.sh`, `scripts/doctor.sh`, `docs/gate.md` or the gate and doctor tests. #499 changes `.devcontainer/README.md`; this plan leaves that file alone (its `codeo gate` row stays true), so no overlap question is raised.
- No invariants document, no shared environment and no `wiki` module are configured. The lock's `host` is `container`, and no task needs the engineer's own host.

## Outcome

_Pending — written at the hand-off._

## Log

- 2026-12-20 — Q1-Q2 raised · cost: codeo 1.4.0 · 1m · fable-5-2 94k in + 713k cached / 7k out · time: model 1m14s · tools 0m13s · network 0m00s · engineer 0m00s · idle 0m00s · wall 1m27s · on linux-x86_64
