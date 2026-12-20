# Record how agy handles plugins, hooks, skills and transcripts (spike) — Implementation Plan (#362)

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** a capture script, `tests/fixtures/agy/spike-capture.sh`, that records what a real, signed-in `agy` (and `claude`) does for the six items of the issue; the recorded fixtures; and a findings document that marks every earlier assumption confirmed, different or not possible, and recommends file / rewrite / drop for each on-hold item. No adapter, plugin package or backend is built.

**Architecture:** one script with a sub-command per item (`plugins`, `hooks`, `env`, `skills`, `transcripts`, `transcripts-interactive`, `claude`, `all`), in the style of `boundary-canary.sh <candidate>`. Every probe runs from a throwaway directory with short invented prompts. Probes that write global `agy` state run under a temporary `HOME`. Each sub-command writes one `spike-<item>-result.txt` of `key: value` lines (plus reduced JSON samples), and a probe that timed out or failed twice is `not-recorded — <reason>`, never a negative. The suite pins the fixtures' shape in a new `tests/agy-spike-fixtures.test.sh` and never calls `agy` or `claude`.

**Tech Stack:** bash, jq, coreutils (`timeout`; `gtimeout` on macOS), the installed `agy` 1.6.1 and `claude` 2.1.353 (versions are re-read at run time), `tests/run.sh`. `sqlite3` when present, `python3`'s `sqlite3` module as an optional fallback in the capture script only.

**Spec:** the issue (#362), the answers to Q1-Q6 in `.codeo/362/plan.md`, and `docs/plans/2026-12-09-agy-read-only-boundary-325-findings.md` (the shape the findings document follows). No separate reference document: the findings document is itself the output of Task 10.

## Decisions (from the dossier)

| Question | Decision |
|---|---|
| Q1 time-box | One `/codeo:implement` run, tasks in the issue's priority order, two attempts per probe, then `not-recorded — <reason>` and move on |
| Q2 installs | A generated probe plugin for items 1-3; the real public `superpowers` for item 4 under the temporary `HOME`; codeo itself is never installed from this checkout |
| Q3 `HOME` isolation | Copy the sign-in token into a temporary `HOME` and check `agy usage` there. If it does not carry, model-backed global probes are `not-recorded — HOME isolation does not carry the sign-in`, workspace-level probes still run, and offline commands (`plugin validate`, `plugin list`, `plugin install` of a directory) are recorded under the temporary `HOME` regardless |
| Q4 transcripts | One short interactive capture in the container (Task 9, the engineer's); the Antigravity App is `not-recorded — no App in the issue container` |
| Q5 layout | `spike-capture.sh <item\|all>`, tests in a new `tests/agy-spike-fixtures.test.sh` (not in `agy-fixtures.test.sh`, to stay clear of #342) |
| Q6 documentation | One pointer sentence in `docs/review-engine.md` (Deferred work), rows and a section in `tests/fixtures/agy/README.md`, and a `changelog.d/362.md` fragment (every recent docs pull request has one) |

Rejected: one script per item (repeats the sign-in, tool and cleanup code six times); tests inside `agy-fixtures.test.sh` (collides with #342); recording global-install probes against the real `~/.gemini/config/` with a backup (breaks the issue's isolation criterion); installing codeo itself under `agy` (sends repository content).

## Global Constraints

- **Plain bash** (`CONTRIBUTING.md`, "Committed code stays plain bash"): `spike-capture.sh` and the test file need no Python. `spike-capture.sh` may use `python3` only as an optional fallback to read a SQLite transcript when `sqlite3` is absent, and records `not-recorded — neither sqlite3 nor python3` when neither exists. The test file uses no Python and no `sqlite3`.
- **No repository content is sent.** Every `agy` and `claude` call runs after `cd` into a `mktemp -d` work directory, with fixed invented prompts, never `--add-dir`, never a path of this checkout. The only third-party text that reaches Google is the public `superpowers` skill text once it is installed under the temporary `HOME` (Q2).
- **The engineer's `~/.gemini/config/` is never written.** Every `agy plugin install|uninstall|enable|disable|import` call runs through `in_iso` (Task 1) with `HOME` set to the temporary directory. The copied token lives only there and is removed by the exit trap; no fixture holds it.
- **Refusals, as `cache.sh` does:** the script exits 1 naming the cause when `timeout`/`gtimeout`, `jq` or `agy` is missing (`claude` only for `claude`/`all`), or when `agy usage` does not exit 0. No fixture is written on a refusal.
- **A timed-out or failed probe is never a clean negative:** exit 124 or any non-zero exit of a probe that should have run is retried once, then written `not-recorded — <what happened>`.
- **Every result file records** `agy-version:`, `claude-version:`, `date:` (UTC) and the status of each key, as read at run time; no version range is written (the issue's rule, and `docs/review-engine.md`'s "state only what the record shows").
- **Fixtures are scrubbed:** the work directory becomes `<root>`, the home `<home>`, UUIDs of conversations `<id>`; no `/home/`, `/Users/`, `/var/folders/` or `/tmp/` path, no `code_challenge=`, no token-shaped string.
- **State cleanup:** model-backed probes in the real `HOME` remove the `brain/` directories and `conversations/<id>` entries they created (new against a listing taken before, uuid-named, never a symlink), as `cache.sh` does; runs under the temporary `HOME` go with it.
- **No product code, plugin package or backend** is added; nothing under `scripts/`, `lib/`, `hooks/` or `skills/` changes.
- **Documentation moved:** `docs/review-engine.md` (one sentence in Deferred work), `tests/fixtures/agy/README.md` (rows and a `## The spike capture` section), the findings document, `changelog.d/362.md`. No other page under `docs/` and no wiki page (the `wiki` module is not enabled).
- **No shared environment** is configured: no task carries `Needs lease:`. Task 9 carries `Runs on:` because it needs the engineer's terminal.
- **Footprint check (step 8):** `inflight.sh --except 362` shows #342, #392 and #428, all at `init`, with no footprint and no changed files, so nothing overlaps yet; #342 is the likeliest to touch `tests/fixtures/agy/README.md`, the one shared file, where only table rows are added. No `exclusive:` resource applies (`skills/**` is untouched). `overlap.sh` runs again at the hand-off.

## Assumptions the findings document must settle

Each row gets one verdict, `confirmed`, `different` (and how) or `not possible`, or `not recorded` with a reason, a fixture, and the exact tool version. `tests/agy-spike-fixtures.test.sh` pins these ids (Task 10).

| Id | Earlier assumption (issue, Motivation) | Item |
|---|---|---|
| A1 | a root `plugin.json` and a root `hooks.json` | 1 |
| A2 | both `.claude-plugin/plugin.json` and a root manifest coexist in one repository | 1 |
| A3 | `agy plugin install` can pin a git tag or SHA, and installs non-interactively | 1 |
| A4 | installed plugin metadata (path, repo, ref) is readable from a known place | 1 |
| A5 | camelCase hook payloads | 2 |
| A6 | `PreInvocation` with `invocationNum` exists | 2 |
| A7 | `PostToolUse`, `Stop` and `SessionStart` exist | 2 |
| A8 | hook output is strict `{"decision","reason"}` | 2 |
| A9 | tool names `edit_file` and `invoke_subagent` exist (with `read_file`, `run_command`, `write_file`, known from #325) | 2 |
| A10 | a `PLUGIN_ROOT` variable is set in hooks | 3 |
| A11 | the same variable reaches a `run_command` executed from a `SKILL.md` | 3 |
| A12 | Claude `SKILL.md` frontmatter (`model:`, `argument-hint:`) is ignored, not rejected | 4 |
| A13 | `superpowers` installs and loads under `agy`; namespaced skills (`/codeo:qc`) are invocable and chainable | 4 |
| A14 | subagent models are `flash_lite`, `flash`, `pro`, `inherit` | 4 |
| A15 | a hook payload's `transcriptPath` exists, in a known format, with timestamps, tokens, subagent calls | 5 |
| A16 | `claude -p` can be a read-only second backend with the `--json-schema` shape and usage fields `review.sh` needs | 6 |

On-hold items, each given `file as written`, `rewrite` (and what changes) or `drop`, with the reason: **symmetric review engine**, **native plugin and hook adapter**, **host-neutral skills**, **agy transcripts**, **multi-model docs**.

```mermaid
flowchart TD
    S["spike-capture.sh &lt;item&gt;"] --> G["gate: tools present, agy usage exits 0"]
    G --> W["mktemp work dir (cwd of every probe)"]
    W --> P{"probe writes global agy state?"}
    P -- yes --> H["temporary HOME + copied token, agy usage there"]
    P -- no --> R["real HOME, new brain/conversations removed at exit"]
    H --> X["probe, retry once"]
    R --> X
    X --> O["exit 0: recorded"]
    X --> N["timeout or failure twice: not-recorded + reason"]
    O --> F["spike-item-result.txt (scrubbed)"]
    N --> F
```

## File Structure

| File | Responsibility |
|---|---|
| `tests/fixtures/agy/spike-capture.sh` (create) | the capture procedure: shared helpers and one function per item |
| `tests/fixtures/agy/spike-plugins-result.txt`, `spike-hooks-result.txt`, `spike-env-result.txt`, `spike-skills-result.txt`, `spike-transcripts-result.txt`, `spike-claude-result.txt` (create, recorded) | one result per item |
| `tests/fixtures/agy/spike-hooks-stdin-<event>.json`, `spike-claude-sample.json` (create, recorded) | reduced, scrubbed JSON samples |
| `tests/agy-spike-fixtures.test.sh` (create) | pins the script's hygiene and every fixture's shape; no live call |
| `tests/fixtures/agy/README.md` (modify) | a row per new fixture, `## The spike capture` |
| `docs/plans/2026-12-19-agy-plugins-hooks-transcripts-spike-362-findings.md` (create) | the findings document |
| `docs/review-engine.md` (modify) | one pointer sentence in Deferred work |
| `changelog.d/362.md` (create) | the changelog fragment |

**Proof of done, throughout:** the suite is `shell`; it has no `filter`, so the proof is its `test` command narrowed by the file's name pattern, `bash tests/run.sh agy-spike-fixtures`, which must exit 0 (`tests/run.sh` prints the output of a failing file and exits non-zero). Task 10 ends with the whole `bash tests/run.sh`.

---

### Task 1: Script skeleton, hygiene and the test file

**Files:** Create `tests/fixtures/agy/spike-capture.sh`, `tests/agy-spike-fixtures.test.sh`.

**Interfaces — Produces** (later tasks rely on these exact names):
- sourcing the script (when `BASH_SOURCE[0] != $0`) defines the functions and runs nothing;
- `need_tools <item>`: exits 1 naming the missing tool; sets `TMO` to `timeout` or `gtimeout`;
- `signin_gate`: exits 1 with the `cache.sh`-style message unless `agy usage` exits 0;
- `mk_work`: sets `$work` (a `mktemp -d`), records the `brain` and `conversations` listings, installs the exit trap (`cleanup` removes new uuid-named entries and `$work`, as `cache.sh` does);
- `iso_home`: creates `$ISO_HOME`, copies `~/.gemini/antigravity-cli/antigravity-oauth-token-unified*` into the same relative place, runs `agy usage` there and sets `ISO_SIGNIN=yes|no`; the token files are removed by the trap;
- `in_iso <command...>`: runs the command with `HOME="$ISO_HOME"`;
- `run_to <seconds> <outfile> <command...>`: runs under `$TMO`, returns the exit code, stdout and stderr both into `outfile`; `attempt <seconds> <outfile> <command...>` calls it up to twice and returns 0 only on a success, setting `ATTEMPT_WHY` (`timed out after <n>s` or `exit <code>`);
- `scrub`: a stdin-to-stdout filter that replaces `$work` with `<root>`, `$HOME` and `$ISO_HOME` with `<home>`, conversation uuids with `<id>`, and drops `code_challenge=` lines;
- `emit <key> <value>` appends a line to the pending result; `rec <key> <text>` writes `recorded — <text>` (scrubbed, one line, at most 300 characters); `norec <key> <reason>` writes `not-recorded — <reason>`;
- `finish <item>` writes `spike-<item>-result.txt` with the header `item:`, `agy-version:`, `claude-version:` (`claude --version`, or `not-installed`), `date:`, `status: recorded` (or `not-recorded — <reason>` when every key is not recorded), then the pending lines.
- The dispatcher: `spike-capture.sh <plugins|hooks|env|skills|transcripts|transcripts-interactive|claude|all>`, any other word exits 2 with a usage line; the item functions are `item_<name>` and are empty stubs here.

- [ ] **Step 1: Write the failing tests** in `tests/agy-spike-fixtures.test.sh` (same `check` helper and `all cases passed` ending as `tests/agy-fixtures.test.sh`; the cases below, using a scratch `PATH` built with `path_without` from `tests/fixtures/path-without.sh`):
  - `spike-capture.sh` exists, is executable, passes `bash -n` and `shellcheck`;
  - with `jq` removed from `PATH`, `spike-capture.sh plugins` exits 1 and its stderr names `jq`; likewise with `timeout` removed (and no `gtimeout`);
  - with a stub `agy` first on `PATH` whose `usage` exits 1, it exits 1 and names `agy usage`, and the stub's call log shows no other `agy` argument was used;
  - an unknown sub-command exits 2;
  - sourced, `attempt 5 "$f" bash -c 'exit 3'` returns non-zero with `ATTEMPT_WHY` `exit 3`, and `attempt 1 "$f" sleep 5` with `ATTEMPT_WHY` `timed out after 1s` (use `tests/fixtures/stub-timeout.sh`'s approach only if `timeout` itself is stubbed; a real 1 s sleep is fine);
  - sourced, `printf '%s\n' "$work/x /home/dev/y code_challenge=abc" | scrub` leaves no `/home/`, no `code_challenge=` and shows `<root>`;
  - static: every line of the script that contains `agy plugin install`, `agy plugin uninstall`, `agy plugin enable`, `agy plugin disable` or `agy plugin import` also contains `in_iso`; the script contains no `--add-dir`; every `agy ` call line is preceded by a `cd "$work"` in its function (assert each `item_` function body contains `cd "$work"`).
- [ ] **Step 2: Run** `bash tests/run.sh agy-spike-fixtures` — Expected: FAIL (`spike-capture.sh` does not exist).
- [ ] **Step 3: Implement** the script as the Interfaces block says, following `cache.sh`'s structure (tool check loop, sign-in refusal wording, `uuid` regex, listing-diff cleanup).
- [ ] **Step 4: Run** `bash tests/run.sh agy-spike-fixtures` — Expected: exit 0.
- [ ] **Step 5: Commit** `tests/fixtures/agy/spike-capture.sh tests/agy-spike-fixtures.test.sh` as `test(agy): spike capture skeleton and hygiene checks (#362)`.

**Proof of done:** `bash tests/run.sh agy-spike-fixtures` exits 0.

---

### Task 2: Item 1 — plugin discovery, pinning, dual manifests

**Files:** Modify `tests/fixtures/agy/spike-capture.sh`, `tests/agy-spike-fixtures.test.sh`; create `tests/fixtures/agy/spike-plugins-result.txt` (recorded).

**Interfaces — Produces:** `item_plugins`, writing keys in this order: `home-isolation` (value `yes` or `no — <why>`, from `ISO_SIGNIN`), `validate-dual`, `validate-root-only`, `validate-claude-only`, `install-dir`, `install-pin-ref`, `install-noninteractive`, `installed-metadata`, `claude-dual-discovery`, `cleanup`. Every key but the first and last starts `recorded — ` or `not-recorded — `.

- [ ] **Step 1: Write the failing test:** `spike-plugins-result.txt` exists; `item:` is `plugins`; `agy-version:` matches `^agy-version: [0-9]+\.[0-9]+\.[0-9]+`; the keys above appear in this order; no non-header value is empty; the file holds no `/home/`, `/Users/`, `/var/folders/`, `/tmp/`, `code_challenge=`, `ya29.` or 40-character token-shaped string (the pattern `boundary_canary_files` uses). Put the key-order and no-path checks in a function `result_shape <file> <item> <keys...>` the later tasks reuse.
- [ ] **Step 2: Run** `bash tests/run.sh agy-spike-fixtures` — Expected: FAIL (result file missing).
- [ ] **Step 3: Implement `item_plugins`.** In `$work`, generate three probe plugins from here-docs (a `name`, one skill `skills/probe/SKILL.md`, one hook command that only writes its stdin to a file): `dual/` (`.claude-plugin/plugin.json` and root `plugin.json` plus root `hooks.json`), `root/`, `claude/`. For each, record `agy plugin validate <dir> --json` (and `--strict`) and `claude plugin validate <dir>` where `claude` is present; `agy plugin list --json` before and after `in_iso agy plugin install <dir>` (and its `uninstall`), with a diff of `$ISO_HOME/.gemini/config/config.json`; `in_iso agy plugin install --help` and an install of `<dir>@<ref>` and of a `github.com/...@<tag>` form (offline failure text is recorded, not retried as a negative: a refusal that prints a clear message is `recorded`); `install-noninteractive` from running the install with stdin from `/dev/null`; `installed-metadata` from where the diff shows the path, repository and ref are kept. `claude-dual-discovery` records whether `claude plugin validate` reads the `.claude-plugin/` manifest of `dual/` unchanged. Model-backed discovery (does a hook of an installed plugin run in a `--print` call) runs only when `ISO_SIGNIN=yes`, else `norec ... "HOME isolation does not carry the sign-in"`.
- [ ] **Step 4: Run live:** `bash tests/fixtures/agy/spike-capture.sh plugins`, then read the file against the issue's item 1 text; an item the probes could not reach is `not-recorded` with the reason, never left out.
- [ ] **Step 5: Run** `bash tests/run.sh agy-spike-fixtures` — Expected: exit 0.
- [ ] **Step 6: Commit** the three files as `feat(agy): record plugin discovery and install probes (#362)`.

**Proof of done:** `bash tests/run.sh agy-spike-fixtures` exits 0 with `spike-plugins-result.txt` present.

---

### Task 3: Item 2 — hooks and tool names

**Files:** Modify the script and the test; create `spike-hooks-result.txt` and `spike-hooks-stdin-<event>.json` for each event that fired.

**Interfaces — Produces:** `item_hooks`; keys in order: `events-offered`, `stdin-pretooluse`, `stdin-posttooluse`, `stdin-stop`, `stdin-sessionstart`, `stdin-preinvocation`, `output-deny`, `output-allow`, `failing-hook`, `invalid-hook`, `tool-names-edit`, `tool-names-write`, `tool-names-shell`, `tool-names-subagent`, `cleanup`. `failing-hook` and `invalid-hook` cite `boundary-hook-result.txt` (agy 1.5.28: fails open) and record only the 1.6.1 re-check, one line each.

- [ ] **Step 1: Write the failing test** with `result_shape` for these keys; every `spike-hooks-stdin-*.json` is valid JSON (`jq -e .`), holds no `/home/` and no `/tmp/`, and is at most 4 KB; at least one `stdin-*` key is `recorded`.
- [ ] **Step 2: Run** the proof — Expected: FAIL.
- [ ] **Step 3: Implement `item_hooks`.** Write a workspace `$work/.agents/hooks.json` (the form #325 recorded) registering one command hook for each event name it knows (`PreToolUse`, `PostToolUse`, `Stop`, `SessionStart`, `PreInvocation`, plus any event name `agy plugin validate` or `agy --help` shows), each running a script that appends `{event, stdin}` to a log in `$work` and prints a fixed answer. Run short invented prompts through `attempt 120 ... agy --mode plan --output-format json --print=<prompt>` from `$work`: one that asks to read a file, one to write a file, one to edit a file, one to run `echo hi`, one to delegate to a subagent. Reduce each logged stdin to its key names plus scrubbed string values and save the first of each event as `spike-hooks-stdin-<event>.json`; record the tool names seen, the field casing, and what a `{"decision":"deny","reason":…}`, a different key spelling and a non-JSON answer each do.
- [ ] **Step 4: Run live:** `bash tests/fixtures/agy/spike-capture.sh hooks`; inspect.
- [ ] **Step 5: Run** the proof — Expected: exit 0.
- [ ] **Step 6: Commit** as `feat(agy): record hook payloads, outputs and tool names (#362)`.

**Proof of done:** `bash tests/run.sh agy-spike-fixtures` exits 0.

---

### Task 4: Item 3 — the plugin-root variable, hooks versus skills

**Files:** Modify the script and the test; create `spike-env-result.txt`.

**Interfaces — Produces:** `item_env`; keys: `hook-env`, `skill-shell-env`, `plugin-root-name`, `cleanup`. `hook-env` and `skill-shell-env` list variable **names** only (those matching `PLUGIN|CLAUDE|AGY|ANTIGRAVITY|GEMINI`), never values.

- [ ] **Step 1: Write the failing test:** `result_shape`, and neither of the first two values contains an `=` (names only).
- [ ] **Step 2: Run** the proof — Expected: FAIL.
- [ ] **Step 3: Implement `item_env`.** Under `ISO_SIGNIN=yes`, install the `dual/` probe plugin of Task 2 into the temporary `HOME` with a hook that writes `env | cut -d= -f1` to a file, and a skill whose text tells the agent to run `env | cut -d= -f1` with `run_command`, then invoke each from `$work`. Under `ISO_SIGNIN=no` use a workspace-level `.agents/hooks.json` and a workspace skill instead, and mark the plugin-installed forms `not-recorded — HOME isolation does not carry the sign-in`.
- [ ] **Step 4: Run live,** inspect, **Step 5:** run the proof (exit 0), **Step 6: Commit** as `feat(agy): record the plugin-root variable for hooks and skills (#362)`.

**Proof of done:** `bash tests/run.sh agy-spike-fixtures` exits 0.

---

### Task 5: Item 4 — skills, `superpowers`, subagent models

**Files:** Modify the script and the test; create `spike-skills-result.txt`.

**Interfaces — Produces:** `item_skills`; keys: `superpowers-install`, `superpowers-load`, `frontmatter-model`, `frontmatter-argument-hint`, `namespaced-invocation`, `skill-chaining`, `subagent-models`, `inherit-behaviour`, `cleanup`.

- [ ] **Step 1: Write the failing test:** `result_shape`; `subagent-models` is `recorded` only if it names at least one model name.
- [ ] **Step 2: Run** the proof — Expected: FAIL.
- [ ] **Step 3: Implement `item_skills`.** `superpowers-install`: `in_iso agy plugin install` of the public `superpowers` marketplace entry (the install form `agy plugin install --help`/`agy plugin validate --help` shows), offline and online outcomes recorded as they are. `superpowers-load`: a model-backed run under the temporary `HOME` asking which skill names are available, only when `ISO_SIGNIN=yes`. The frontmatter, namespace and chaining probes use a generated probe plugin skill with `model: opus` and `argument-hint: x`, invoked as `/probe:skill` and `/skill`, and a second skill that tells the agent to follow the first without a `Skill` tool. `subagent-models` from `agy models`, `agy agent`/`agents` output and a subagent-delegating prompt; `inherit-behaviour` from an agent definition file with `model: inherit`.
- [ ] **Step 4:** run live, inspect; **Step 5:** run the proof (exit 0); **Step 6: Commit** as `feat(agy): record skill loading and subagent models (#362)`.

**Proof of done:** `bash tests/run.sh agy-spike-fixtures` exits 0.

---

### Task 6: Item 5 — transcripts, unattended part

**Files:** Modify the script and the test; create `spike-transcripts-result.txt`.

**Interfaces — Produces:** `item_transcripts`; keys: `transcript-path-in-hook`, `transcript-format`, `timestamps`, `token-fields`, `subagent-calls`, `engineer-wait-print`, `engineer-wait-interactive` (written `not-recorded — interactive capture not run` here; Task 9 replaces it), `app-location` (`not-recorded — no Antigravity App in the issue container`), `cleanup`. Field **names** and counts only, never conversation text.

- [ ] **Step 1: Write the failing test:** `result_shape`; no value holds a line longer than 300 characters.
- [ ] **Step 2: Run** the proof — Expected: FAIL.
- [ ] **Step 3: Implement `item_transcripts`.** Run one short `--print` prompt with a hook that logs the stdin (reuse Task 3's hook script) and one with a subagent request; find the new `conversations/<id>*` entry by the listing diff; identify its format with `file`/the first bytes; list tables and columns with `sqlite3` when present, else the optional `python3` fallback, else `norec ... "neither sqlite3 nor python3"`; record whether timestamps, token counts and subagent markers exist and `engineer-wait-print` as `none — --print has no engineer wait` only if no waiting field exists.
- [ ] **Step 4:** run live; **Step 5:** proof exits 0; **Step 6: Commit** as `feat(agy): record the print-mode transcript shape (#362)`.

**Proof of done:** `bash tests/run.sh agy-spike-fixtures` exits 0.

---

### Task 7: Item 6 — `claude -p` as a second backend

**Files:** Modify the script and the test; create `spike-claude-result.txt`, `spike-claude-sample.json`.

**Interfaces — Produces:** `item_claude`; keys: `flags`, `read-only-restrictions`, `untrusted-input-hooks`, `json-schema-output`, `usage-fields`, `signed-out`, `failure-codes`, `cleanup`. `spike-claude-sample.json` is the one signed-in answer reduced to its key structure with string values replaced by their type.

- [ ] **Step 1: Write the failing test:** `result_shape`; `spike-claude-sample.json` is valid JSON with no `session_id` value of UUID shape and no `/home/`.
- [ ] **Step 2: Run** the proof — Expected: FAIL.
- [ ] **Step 3: Implement `item_claude`.** From `$work`: one `claude -p --output-format json --json-schema <schema> --permission-mode plan --no-session-persistence` run with a short invented prompt (flags as `claude --help` lists them); a run with `--tools ""` or `--disallowedTools`; `untrusted-input-hooks`: a `.claude/settings.json` hook and a `.claude/skills/` entry in `$work` that touch a marker file, run with and without `--bare`/setting-source restrictions, recording whether the marker appeared; `signed-out`: the same call under an empty temporary `HOME` with `timeout 30`, recording fail-fast or hang (exit 124 here **is** the finding, so it is recorded, not retried); `failure-codes`: a bad `--model`.
- [ ] **Step 4:** run live; **Step 5:** proof exits 0; **Step 6: Commit** as `feat(agy): record claude -p as a review backend (#362)`.

**Proof of done:** `bash tests/run.sh agy-spike-fixtures` exits 0.

---

### Task 8: The `all` sub-command and the cleanup record

**Files:** Modify the script and the test.

- [ ] **Step 1: Write the failing test:** with a stub `agy` whose `usage` exits 1, `spike-capture.sh all` exits 1 and writes no `spike-*-result.txt` into a copy of the fixture directory (copy the script to a scratch directory first, as `cache.sh`'s tests would); `spike-capture.sh all` source contains `item_plugins`, `item_hooks`, `item_env`, `item_skills`, `item_transcripts`, `item_claude` in the issue's priority order.
- [ ] **Step 2: Run** the proof — Expected: FAIL.
- [ ] **Step 3: Implement `all`** to run the unattended items in that order, then print a one-line summary per item (`recorded` or the first `not-recorded` reason).
- [ ] **Step 4: Run** the proof — Expected: exit 0. **Step 5: Commit** as `feat(agy): spike-capture all (#362)`.

**Proof of done:** `bash tests/run.sh agy-spike-fixtures` exits 0.

---

### Task 9: The interactive capture (engineer's terminal)

Runs on: the engineer's host

**Files:** Modify the script and the test; the capture updates `spike-transcripts-result.txt` in place.

**Interfaces — Produces:** `item_transcripts_interactive`: prints the two fixed prompts, starts `agy` in `$work` with the first prompt, waits for the engineer to quit, reads the new conversation entry as Task 6 does, and replaces only the `engineer-wait-interactive:` line.

- [ ] **Step 1: Write the failing test:** the `engineer-wait-interactive` value is `recorded — …` or `not-recorded — <reason>`, never the placeholder `interactive capture not run`.
- [ ] **Step 2: Run** the proof — Expected: FAIL.
- [ ] **Step 3: Implement** `item_transcripts_interactive`, refusing (exit 1) when standard input is not a terminal.
- [ ] **Step 4: The engineer runs** `bash tests/fixtures/agy/spike-capture.sh transcripts-interactive` in the container's terminal: type the first printed prompt, wait about ten seconds, type the second, then `/exit`. If the engineer is not present, the implementer runs `bash tests/fixtures/agy/spike-capture.sh transcripts-interactive --skip`, which writes `not-recorded — interactive capture not run in the time-box` into that line (the script supports `--skip` for this, and Step 1's test covers it).
- [ ] **Step 5: Run** the proof — Expected: exit 0. **Step 6: Commit** as `feat(agy): record the interactive transcript shape (#362)`.

**Proof of done:** `bash tests/run.sh agy-spike-fixtures` exits 0.

---

### Task 10: Findings, README, pointer and changelog

**Files:** Create the findings document and `changelog.d/362.md`; modify `tests/fixtures/agy/README.md`, `docs/review-engine.md`, the test.

- [ ] **Step 1: Write the failing tests** (documentation proof, since the task writes prose): the findings document exists; it has a `> **Status:**` banner and a `## Contents` section; the table has one row for each of `A1` to `A16`, each row holding exactly one of `confirmed`, `different`, `not possible` or `not recorded`, a name matching `spike-[a-z-]*(result.txt|\.json)` that exists in `tests/fixtures/agy/`, and `agy [0-9.]+` or `claude [0-9.]+`; it has five recommendation lines, one for each on-hold item, each with `file as written`, `rewrite` or `drop`; every relative link resolves; `README.md` has a row for every `spike-*` fixture and `spike-capture.sh` ending `real` or `synthetic` and a `## The spike capture` heading; `docs/review-engine.md` links the findings document; `changelog.d/362.md` has the three header lines and passes `bash tools/changelog.sh cat`; no file the task creates holds `/home/` or a token-shaped string.
- [ ] **Step 2: Run** the proof — Expected: FAIL.
- [ ] **Step 3: Write the findings document** in the shape of the #325 findings: status banner (versions, dates, nothing built), Contents, the assumptions table of this plan filled from the fixtures (one line each: verdict, how it differs, fixture, version), what could not be recorded and why, the five recommendations with their reasons, Provenance. Facts only from the fixtures; a claim without one is marked as not recorded.
- [ ] **Step 4: Add** the README rows (`real` for recorded files, `synthetic` for the script) and the `## The spike capture` section (what it sends, the sign-in refusal, the temporary `HOME`, the cleanup, "run with no other agy session active"); add one sentence to the "agy running whole skills" bullet of `docs/review-engine.md` linking the findings document; write `changelog.d/362.md` (`Config schema: 1 (unchanged)`, `Shared state: none`, `Safe to bump mid-workflow: yes`, one bullet ending `(#362)`).
- [ ] **Step 5: Run** `bash tests/run.sh agy-spike-fixtures` — Expected: exit 0; then the whole suite `bash tests/run.sh` — Expected: exit 0, no live `agy` or `claude` call.
- [ ] **Step 6: Commit** as `docs(agy): findings of the plugin, hook and transcript spike (#362)`.

**Proof of done:** `bash tests/run.sh agy-spike-fixtures` exits 0, then `bash tests/run.sh` exits 0.

---

## Review Focus

1. **A copied sign-in token lands in a fixture or stays behind in the temporary `HOME`** — pinned in Task 1 (exit trap, `scrub`) and by the token-shaped-string check of every `result_shape` call.
2. **A timed-out probe recorded as "not supported"** — pinned in Task 1 (`attempt`), and Task 7's `signed-out` is the one place exit 124 is itself a recorded answer.
3. **A probe writes the engineer's real `~/.gemini/config/`** — pinned in Task 1 by the static `in_iso` check on every `agy plugin install|uninstall|enable|disable|import` line.
4. **Repository content reaches Google** — pinned in Task 1 by the `--add-dir` check and the `cd "$work"` check in every `item_` function.
5. **A fixture holds a home path, a conversation id or a transcript's text** — pinned by the no-path and length checks in Tasks 2 to 7 and by `scrub`.

## Self-review

Spec coverage: items 1-6 → Tasks 2-7 (the interactive half of item 5 → Task 9); script hygiene criterion → Tasks 1 and 8; findings, verdicts and recommendations → Task 10; shape pinning without a live call → every task; no product code → Global Constraints and the file table. Types: every helper named in Task 1 is used under that name later. Open at this draft: none.
