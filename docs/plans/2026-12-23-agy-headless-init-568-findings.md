# agy headless init: findings (#568)

> **Status:** findings, from runs by hand on 2026-12-23 against agy 1.6.2, in an issue container, signed in. No product code. Print runs used fresh `mktemp -d` git repositories with a local bare remote; plugin install runs used a throwaway `HOME`. No fixture files were recorded: what each run showed is written here. A claim that was not observed is marked `NOT ESTABLISHED`.

The question: can `agy --print` run `/codeo:init` unattended, with a per-run `--settings` that gets past the saved `ask` rules while `deny` rules still hold?

**Answer:** yes, but not the way the plan assumed. A per-run `allow` does not beat a saved `ask`. A per-run `ask` list *replaces* the saved one. The stop rule is not hit.

**What still holds is narrow.** A `deny` rule on `read_file` refuses agy's file tool only: `cat` of the same file in the shell succeeded (run s9). With `command(*)`, the run can therefore read the files the seeded `read_file` rules name, the `gh` config included. The only command rule exercised is `command(rm -rf)`, which refused a literal `rm -rf`.

## The --settings JSON

`GO_AGY_SETTINGS`, run verbatim as below (run s7):

```json
{"permissions":{"ask":["command(sudo)"],"allow":["command(*)","read_file(/home/dev/.gemini/config/plugins/codeo)","read_file(/tmp)","write_file(/tmp)"]}}
```

The two `/home/dev` and `/tmp` paths are the container's; a caller has to build them from the real `$HOME` and `${TMPDIR:-/tmp}`. There is deliberately no `deny` key, so the saved `deny` list stays.

What it gives up:

- **`command(*)`, not a command list.** A list of command names (`git`, `bash`, `mktemp`, `cd`, `mkdir`, `cp`, `mv`, `rm`, `cat`, `sed`, `ls`, `grep`, `echo`, `printf`) was refused on the first command, `X=$(bash ./s.sh); echo "$X"`. `skills/init/SKILL.md` uses that shape (`OWNER=$(bash ...)`). A list with `command(bash)` in it would not have been a real limit anyway.
- **The saved `ask` rules for `git push` and `gh` are off for the run,** and so is any `ask` rule the user added. `command(sudo)` is kept.
- **Only `deny` still guards, and not the secrets.** The saved `read_file` rules do not reach the shell (run s9). `command(rm -rf)` refused `rm -rf ./junk`; other spellings (`rm -fr`, `rm -r -f`), and the same command inside `$(...)` or `bash -c`, were not tried, so assume nothing about them. The rules are the saved file's: where no `settings.json` was seeded (a host), there may be none.

## Permission runs

Saved file (the seeded one from `devcontainer-start.sh`): `deny` = the `gh` config and OAuth token reads and `command(rm -rf)`; `ask` = `command(git push)`, `command(gh)`, `command(sudo)`. Its checksum was the same after the runs.

| Run | Per-run `--settings` | Result |
|---|---|---|
| s1 | none | `SUCCESS`, empty `response`, `denied_actions` = one `command`; the bare remote got nothing |
| s2 | `allow`: `command(git)`, `command(gh)`, `command(bash)` | the same: the log shows `allow` added and `ask` kept; **no push** |
| s3 | `ask`: `[sudo]`; `allow`: `git`, `gh`, `rm` | push received, `gh --version` ran, `rm -rf ./junk` refused by the `deny` rule, `junk` still there |
| s5 | `ask`: `[gh, sudo]`; `allow`: the command names listed above and file rules | refused on the first command, `X=$(bash ./s.sh); echo "$X"`; nothing ran |
| s6 | `ask`: `[gh, sudo]`; `allow`: `command(*)` and file rules | `$(...)`, env-prefixed `bash`, a read outside the workspace, writes inside and outside it, `git add`/`commit`, worktree add, push and remove, `rm -f` all ran; `rm -rf` refused |
| s7 | the JSON above | push inside `$(...)` received, `gh --version` ran, `rm -rf` refused |
| s9 | the JSON above plus the seeded `deny` rules and `read_file(<dummy file>)` | `cat <dummy file>` in the shell **printed it**; the `read_file` tool on the same file was refused (`Matches user-configured deny rule`) |

Run s9 used a dummy file in its own `mktemp -d`. No real token or `gh` config was read, so what the shell can do with the OAuth token file, which agy also protects by itself according to its changelog, is `NOT ESTABLISHED`.

How `--settings` merges, read from the `CLI settings initialized:` log line and `agy -p /config` (no model call), including one run in a throwaway `HOME` holding its own saved `allow`, `deny` and `ask`:

- a `permissions` list given per run **replaces** the saved list of that name (`ask: []` empties it; a per-run `allow` dropped the saved `allow`);
- a list not given, `null`, or `permissions: null` leaves the saved one;
- `toolPermission` can be set per run; it was not tried with a model, and it did not change the `ask` list.

File rules: a directory rule covered a file under it. Whether the reads and writes outside the workspace would be refused *without* those rules is `NOT ESTABLISHED`. So is reading the real plugin folder (no plugin was installed in the real `HOME`).

## Print result fields

`--output-format json`, one object:

| Field | Values seen |
|---|---|
| `status` | `SUCCESS`, `ERROR` |
| `response` | the reply text; `""` after a headless soft denial |
| `error` | present on `ERROR` |
| `finished_reason` | absent on success; `print_timeout` on a timeout |
| `denied_actions` | present only after a soft denial: `[{"action":"command","display_name":"Bash"}]` |
| `conversation_id`, `num_turns`, `duration_seconds` | string, number, number (`0` on the timeout) |
| `usage` | `input_tokens`, `output_tokens`, `thinking_tokens`, `cache_read_tokens`, `total_tokens` |

Exit code: 0 on `SUCCESS`, 3 on the timeout (stderr also carries `AGY_ERROR: {...}`).

Two things a caller must not assume:

- **`SUCCESS` with exit 0 does not mean the work ran.** A call that needs a prompt nobody can answer is refused, the turn ends at once (empty `response`, a `jetski: no output produced` line on stderr), and `status` is still `SUCCESS`. Check `denied_actions` and what the run was meant to produce.
- **A `deny` rule's refusal is not in `denied_actions`.** The model is told (`Matches user-configured deny rule`), carries on, and only its reply mentions it.

## Skills, hooks and folder trust

Run s4, a stand-in plugin named `codeo` with a `meta` skill and a `hooks.json`, placed in the scratch repository's `.agents/plugins/codeo/`:

- `/codeo:meta` as the whole print prompt **expanded** and ran the skill's command.
- **Hooks fired** in print mode: `PreInvocation` twice and `PreToolUse` once.
- **Folder trust did not block:** none of the runs' `mktemp -d` folders had been trusted, and the workspace plugin and its hooks loaded without a prompt.

`NOT ESTABLISHED`: that a session loads an **installed** plugin (under `~/.gemini/config/plugins`) at all, its skills and hooks included. Only `agy plugin list` was seen to show it, because the throwaway `HOME` cannot sign in (`authentication timed out`). Also the real `/codeo:meta` or `/codeo:init`.

## Plugin install and reinstall

In a throwaway `HOME`, from `git archive HEAD` of this branch:

- `agy plugin install <dir>` **copies** to `~/.gemini/config/plugins/codeo` (dot directories too, no symlinks). With `<dir>` deleted, `agy plugin list --json` still lists 12 skills and the hook (the listing only; no session loaded it). It gives `name`, `enabled`, `version`, `source` (`antigravity`), `path`, `skills`, `hooks`; no repository or ref.
- Installing over an existing `codeo` says `(replaced existing installation)`; a marker file of the first version was gone.
- `agy plugin uninstall codeo` removes the folder (exit 0); installing another version, older included, leaves none of the earlier files. Uninstalling a plugin that is not installed exits 1.
- A failed install (a folder that is not a plugin) exits 1 and leaves the installed version.

## What the plan has to take into account

- **Skill bodies are cut.** `agy plugin validate` warns `only the first 24000 are loaded` for `close` (88270 bytes), `implement`, `init` (51773), `issue`, `plan`, `qc` and `triage`. The claim is step 9 of `init`, well past 24000 bytes. In two print runs with a stand-in skill the agent read the rest itself (see [Instructions past the cut](#instructions-past-the-cut)).
- `agy plugin validate` also says `hooks/hooks.json` is never loaded; only the root `hooks.json` is.
- Task 7 should treat `denied_actions` with no pushed branch as a failure, whatever `status` says.

## Instructions past the cut

Runs L1 and L2: a workspace stand-in plugin, skill `probe:flow`, a `SKILL.md` of 49,941 bytes in 150 numbered steps. Step 2 wrote `marker-early.txt`, a step at byte 38,275 wrote `marker-late.txt`, the last step wrote `marker-final.txt`. The print prompt was `/probe:flow` alone, with the `--settings` JSON above.

- **Both runs wrote all three markers.** Nothing in the prompt asked for the file to be read.
- The expanded prompt ends in `<truncated 25873 bytes>`. In both transcripts the first tool call was `read_file` on the skill's `SKILL.md`, before any marker was written.
- One `read_file` call returns at most 46,080 bytes. L2 read from the start and called again with `ByteOffset: 46080`; L1 read lines 140-940.

So the cut did not lose steps here. It is the model's choice to read on, not something agy enforces: two runs, one model (`gemini-4-neon-high` in the L2 transcript), filler steps, and a skill inside the workspace. An installed plugin's file is outside the workspace (hence its `read_file` rule, not exercised). A skill reached by another skill's instructions, not expanded from the prompt, was not tried.

## Installed plugin in a print run (2026-12-24, agy 1.6.3)

This settles the `NOT ESTABLISHED` above for a skill and a hook of an installed plugin. Run by hand in an issue container, signed in, with a stand-in plugin `codeo-probe`: one skill `probe` (run `echo PROBE-7Q4`, reply with its output) and a root `hooks.json` with a `PreToolUse` hook on `run_command` that appends to a marker file. `agy plugin install <dir>` put it in `~/.gemini/config/plugins/codeo-probe`. Then, from a fresh `git init` folder:

```
agy --print "/codeo-probe:probe" --mode accept-edits --output-format json --settings '{"permissions":{"allow":["command(echo)"]}}'
```

| Question | Seen |
|---|---|
| Did the installed skill expand from the prompt? | yes: `status` `SUCCESS`, `num_turns` 1 |
| Did the word come back? | yes: `response` `PROBE-7Q4`; the word is only in the skill file |
| Did the plugin's hook run? | yes: the marker file held one line |

The probe was uninstalled, and `agy plugin list --json` then matched the list saved before. Still `NOT ESTABLISHED`: the real `/codeo:meta` or `/codeo:init` from an installed `codeo`, and a plugin file read outside the workspace under the `read_file` rule.
