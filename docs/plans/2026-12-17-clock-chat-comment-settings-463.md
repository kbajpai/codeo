# Make the clock's chat and comment output configurable — Implementation Plan (#463)

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Three optional keys in `.codeo/config.json` (`clock.chat`, `clock.comment`, `clock.stepTokens`) decide what the clock prints in chat and posts on the issue. By default a step prints nothing about the clock; `/codeo:close` prints the workflow summary once and posts it with a per-model Tokens table. `clock.sh snap`, `clock.sh log` and the dossier `## Log` lines record everything, whatever the keys say.

**Architecture:** `scripts/clock.sh` owns every decision (Q2 A). One function reads and validates `clock.*` from `.codeo/config.json` under the git top level (the working directory when there is no repository), and `table`, `run --chat` and `run --comment` call it; the skills never read the keys. `run` also aggregates the Log lines' model groups into a `models` list that feeds the Tokens-by-model table, the `<details>` block and the posted record.

```mermaid
flowchart LR
    S["clock.sh snap (always)"] --> L["clock.sh log → dossier ## Log (always)"]
    S --> T["clock.sh table"]
    CFG[(".codeo/config.json clock.*")] --> T
    CFG --> RC["clock.sh run --chat / --comment"]
    T -->|"chat = step"| STEP["compact 4-line table in chat"]
    T -->|"chat = off or summary"| NONE1["prints nothing"]
    L --> R["clock.sh run: counted Log entries"]
    R --> RC
    RC -->|"chat = summary or step"| SUM["workflow total + Tokens by model (plain) in chat at /codeo:close"]
    RC -->|"comment = summary"| CMT["comment body: total + details + record"]
    RC -->|"comment = off"| NONE2["empty body, nothing posted"]
    CMT --> CMP["clock.sh compare (reads the record)"]
```

**Tech Stack:** Bash, jq, the repository's `shell` suite (`bash tests/run.sh [pattern]`), `bash tools/shellcheck.sh`.

**Spec:** none — issue #463 is the specification; the three open choices are Q1-Q3 in `.codeo/463/plan.md`. The standing references, `docs/clock.md` and `docs/configuration.md`, are updated by Tasks 1 and 5.

## Decisions

| Choice | Decision | Rejected, and why |
|---|---|---|
| Per-model table in chat (Q1) | Plain `**🪙 Tokens by model (<total>)**` table from `run` and `run --chat`; `<details><summary>🪙 Tokens by model (<total>)</summary>` only in `--comment` | `<details>` in both: raw tags in a terminal. GitHub-only: with `clock.comment: off` nobody sees the figures |
| Who gates (Q2) | `clock.sh`: `table`, `run --chat` and `run --comment` print nothing when their key says off; `--force` overrides; plain `run` and `--json` are never gated. `/codeo:close` posts only when the body is not empty | A `setting` verb or `config.sh get` in the skills: the rule would be restated at three ends, and nothing would validate it |
| The record (Q3) | `models: [{model, input, cached, output, total}]` added at the top level of `--json` and of the `<!-- codeo-clock {...} -->` line; Claude models first, then agy, each sorted by label; absent when no tokens were recorded | Markdown only: the per-model sums would be unrecoverable from the record |
| Invalid values | `clock.sh: clock.chat must be off, summary or step, got <v>` and the like, exit 1, before any output | Falling back to the default: a typo would silently change what is printed or posted |

## Global Constraints

- **Invariants:** no invariants document is configured, so there is nothing to check against.
- **Recording is untouched.** `clock.sh snap`, `clock.sh log`, `usage.sh` and the Log line format do not change and read no `clock.*` key. The bucket arithmetic in `lib/clock.jq` does not change. No money anywhere.
- **Defaults** (key absent or no config file): `clock.chat` `summary`, `clock.comment` `summary`, `clock.stepTokens` `false`. A step therefore prints nothing about the clock until `clock.chat` is `step`; this is the one visible change for a project that sets nothing.
- **Validation** runs wherever a key is read (`table`, `run --chat`, `run --comment`), covers all three keys each time, and ends in a one-line `clock.sh: …` error with exit 1. A config that is not valid JSON, or a `clock` that is not an object, fails the same way. `--force` skips the gating, never the validation.
- **Failures stay visible.** A skill that gets a non-zero exit from `clock.sh snap` or `clock.sh table` prints `clock: unavailable — <the one line it printed>` whatever `clock.chat` says, so an invalid `clock.*` value is shown in chat. The Log line still gets its time part, because `snap` and `log` do not read the keys.
- **`clock.comment: off`** posts nothing at `/codeo:close`, so the issue has no `<!-- codeo-clock -->` record and `clock.sh compare` without `--file` skips it. `docs/clock.md` says so; `clock.sh run <N> --comment --force` builds the body by hand.
- **Compatibility.** `clock.sh compare` checks only the record fields it uses, so the added `models` field breaks neither an old `compare` on a new record nor a new one on an old record.
- **Shell:** bash 4.3 or later, and the macOS check's `/bin/bash -n` on host scripts is not touched (no file under `.devcontainer/` changes).
- **No shared environment is configured**, so no task carries `Needs lease:` and no task runs on the engineer's own host. Every task is proved in this checkout.
- **Documentation moved:** `docs/clock.md`, `docs/configuration.md`, `docs/handoff.md` (the closing-block bullet), `docs/first-workflow.md` (one sentence); each has its own task. No page under `docs/` is otherwise wrong after the change; there is no `wiki` module.
- **Coordination with #455:** both plans add rows to `docs/configuration.md`'s "Models and checks" table; this plan's rows go last in the group (Task 1). `sequenced:` records `beside #455` (Q4).
- **Leases:** the footprint holds `skill:init`, `skill:plan`, `skill:implement`, `skill:qc` and `skill:close`.

## File Structure

| File | Change |
|---|---|
| `scripts/clock.sh` | settings reader; `table` gating, `--force`, compact rendering (shares and bars removed); `run`: `--chat`, `--force`, per-model aggregation, `models` in the JSON, the Tokens-by-model block, `<details>` in `--comment`; header comment and usage lines |
| `lib/config-keys.tsv`, `lib/env.sh` (header) | the keys `clock`, `clock.chat`, `clock.comment`, `clock.stepTokens` |
| `tests/readme.test.sh` | `known_keys` gains the three keys |
| `tests/clock.test.sh`, `tests/fixtures/clock/**` | new and changed cases and fixtures (below) |
| `tests/clock-skills.test.sh` | the pins for the table step and the three close one-liners |
| `skills/{init,plan,implement,qc,close}/SKILL.md` | the table step (all five); the summary print and the guarded post at the three ends (close) |
| `docs/clock.md`, `docs/configuration.md`, `docs/handoff.md`, `docs/first-workflow.md` | as in Tasks 1 and 5 |
| `changelog.d/463.md` | new |

## The output, as it must read

Compact step table (`clock.sh table`, `clock.chat` `step`); exactly four lines, no blank line inside:

```
**⏱️ `/codeo:qc` · 12m 35s** · 🪙 **228k**
| 🧠 Model | 🛠️ Tools | 🌐 Network | 🙋 Engineer | 💤 Idle |
|--:|--:|--:|--:|--:|
| 4m 12s | 1m 05s | 0m 38s | 6m 40s | 0m 00s |
```

An unmeasured remainder appends a `❓ Unmeasured` column (its time in the row), and an unmeasured bucket reads `unmeasured` in its cell. With `clock.stepTokens` `true`, a blank line and the model table follow: `| Model | Input | Cached | Output | Total |` with one row per main model, subagent model (`(subagents)`) and agy model, and a bold **All models** row only when there is more than one row.

Workflow summary (`run`, `run --chat`): the existing `🏁 Workflow total` table and footnote, then, when any tokens were recorded:

```
**🪙 Tokens by model (1.6M)**

| Model | In | Cached | Out | Total |
|---|--:|--:|--:|--:|
| fable-5-2 | 96k | 1.2M | 18k | 1.3M |
| sonnet-5-5 | 41k | 380k | 4k | 425k |
| agy gemini-4-neon-high | 15k | 18k | 5k | 38k |
| **All models** | **152k** | **1.6M** | **27k** | **1.8M** |
```

`--comment` writes the same table inside `<details><summary>🪙 Tokens by model (1.6M)</summary>`, a blank line after the summary line and one before `</details>`, placed after the footnote and before the `Machine:` line. A single model gives one row and no **All models** row; no recorded tokens gives no block at all.

---

### Task 1: Register the keys and document them

**Files:** `lib/config-keys.tsv`, `lib/env.sh`, `tests/readme.test.sh`, `docs/configuration.md`

- [ ] **Step 1: the failing test.** In `tests/readme.test.sh` add `clock.chat clock.comment clock.stepTokens` to `known_keys` (a space-separated list, so append them to its last line). Run `bash tests/run.sh readme`; it fails with `FAIL config-keys: … clock.chat …` (the key is in `known_keys` but not in the table).
- [ ] **Step 2: register.** Add four lines to `lib/config-keys.tsv`, after `wiki.publish`: `clock`, `clock.chat`, `clock.comment`, `clock.stepTokens`. Add `clock{chat,comment,stepTokens}` to the key list in the header of `lib/env.sh`, with a three-line description (values, defaults, "read only by scripts/clock.sh").
- [ ] **Step 3: document.** In `docs/configuration.md`, group "Models and checks", add three rows in the table's format, **after the `ci.requiredChecks` row** (the last row of the group), so the insertion sits apart from the `review.agy.*` rows #455 adds in the same table (Q4: proceed beside #455; whichever merges second keeps both):
  - `clock.chat` — no — `summary` — what each value prints (`off`: no clock table in chat; `summary`: nothing per step, the workflow summary once at `/codeo:close`; `step`: the compact table at every step as well); anything else makes `clock.sh` stop with `clock.sh: clock.chat must be off, summary or step`.
  - `clock.comment` — no — `summary` — `summary` posts the workflow total, with its per-model Tokens table, on the issue at `/codeo:close`; `off` posts nothing, so `clock.sh compare` without `--file` skips that issue.
  - `clock.stepTokens` — no — `false` — `true` adds the per-model Tokens table under the compact step table when `clock.chat` is `step`; a JSON boolean, anything else is refused.
  Each row links `clock.md#the-settings`.
- [ ] **Step 4: proof.** `bash tests/run.sh readme` exits 0, and `bash tests/run.sh doctor` exits 0 (the `config-keys` check reads the table). If a test compares `lib/env.sh`'s header with the table, `bash tests/run.sh config` covers it; run it too.

### Task 2: `clock.sh table`: settings, gating, the compact table

**Files:** `scripts/clock.sh`, `tests/clock.test.sh`, `tests/fixtures/clock/`

- [ ] **Step 1: the failing tests** (new section `# --- clock settings and the compact table ---` in `tests/clock.test.sh`; run every case in a scratch git repository, `git -C "$d" init -q`, so the settings come from `$d/.codeo/config.json`, and `cd "$d"` first):
  - `clock_table_prints_nothing_by_default`: no config, then `{"clock":{"chat":"off"}}`, then `"summary"`; `clock.sh table snap-known.json` prints nothing and exits 0.
  - `clock_table_step_is_compact`: with `chat` `step`, the output equals `tests/fixtures/clock/table-known.md`, which you now rewrite by hand from `snap-known.json` (wall 755 s, buckets 252/65/38/400/0, its All models total) in the four-line form above. Same for `table-unmeasured.md` (the `❓ Unmeasured` column and an `unmeasured` model cell) from `snap-unmeasured.json`. The heading is `**⏱️ \`/codeo:qc\` · 12m 35s** · 🪙 **<total>**`; stdin (`-`) gives the same.
  - `clock_table_force`: with no config, `table --force snap-known.json` (and `table snap-known.json --force`) equals `table-known.md`; with `chat` `off`, the same.
  - `clock_table_step_tokens`: `stepTokens` `true` appends a blank line and the model table; with one model there is no **All models** row, with `snap-known.json`'s several rows there is one; `stepTokens` `false` or absent appends nothing. agy rows keep their `(<n> run(s), <m>m <ss>s)` label.
  - `clock_table_invalid_settings`: each of `{"clock":{"chat":"loud"}}`, `{"clock":{"comment":"step"}}`, `{"clock":{"stepTokens":"true"}}`, `{"clock":"x"}` and a config that is not JSON exits 1, prints nothing on stdout, and prints on stderr one line starting `clock.sh: ` that names the key (`clock.chat`, `clock.comment`, `clock.stepTokens`, `clock`, `invalid JSON`); with `--force` the exit is still 1. `clock.sh log` and `clock.sh snap` with the same bad config still succeed.
  - Delete the cases that only test shares or bars (`clock_table_shares_sum_to_100` and the `thirds` assertion) and the `Performance:` heading assertion; keep `clock_table_rows_have_header_cell_count` and `clock_table_escapes_cell_text_and_has_no_money`, with `--force` and `chat` `step`. Remove `snap-thirds.json` and `snap-half.json` only if `grep -r snap-thirds tests` shows nothing else uses them.
  Run `bash tests/run.sh clock`; it fails on the new cases (today `table` prints the old table whatever the config).
- [ ] **Step 2: the settings reader.** Near the top of `scripts/clock.sh`, after `die`: `clock_settings`, which finds the config (`$(git rev-parse --show-toplevel 2>/dev/null || echo "$PWD")/.codeo/config.json`), treats a missing file as all defaults, otherwise runs `jq` once and sets `CHAT`, `COMMENT`, `STEPTOKENS`. Fail with `die` (so the `clock.sh:` prefix and exit 1) for: invalid JSON (`clock.sh: invalid JSON in <path>`), `clock` present and not an object, `clock.chat` not one of `off`/`summary`/`step`, `clock.comment` not `off`/`summary`, `clock.stepTokens` present and not a JSON boolean (a string `"true"` is refused). Messages: `clock.chat must be off, summary or step, got <value>` and the equivalents.
- [ ] **Step 3: the table.** In the `log`/`table` branch, parse `--force` from the arguments of `table` (position independent; one source argument remains, so `usage: clock.sh table <snap-file|-> [--force]`). After the snapshot is validated, call `clock_settings`; unless `--force` or `CHAT == step`, `exit 0` with no output. Replace the time-table block with the compact one above: reuse `defs`, the unmeasured remainder (`secs`), `codeo_md_cell` for the skill name, and the existing token-row jq; delete the share/bar jq and its `bar` def. The token table prints only when `STEPTOKENS == true`, without its `**🪙 Tokens**` heading, after one blank line, dropping the All models row when it is the only other row's duplicate (exactly one non-`all` row).
- [ ] **Step 4: the header comment.** Update the `table` paragraph at the top of `clock.sh` and its usage line (`table <snap-file|-> [--force]`); say which key gates it.
- [ ] **Step 5: proof.** `bash tests/run.sh clock` exits 0, and `bash tools/shellcheck.sh` exits 0.

### Task 3: `clock.sh run`: per-model tokens, `--chat`, `--force`, the gated comment

**Files:** `scripts/clock.sh`, `tests/clock.test.sh`, `tests/fixtures/clock/`

- [ ] **Step 1: the failing tests** (section of `clock.sh run` in `tests/clock.test.sh`; reuse the dossier fixtures under `tests/fixtures/clock/dossiers/`, run in a scratch repo as in Task 2 when a key matters):
  - `clock_run_models_block`: `run <N> --dir <fixture>` ends its table (and footnote) with the Tokens-by-model block; update `run-ok.md` by hand from the fixture's Log lines (sum each model's rounded in, cached and out over the counted entries, as the `entry` function does); heading total equals the Total row's Tokens cell.
  - `clock_run_models_agy`: a dossier with an `agy gemini-… 15k in + 18k cached / 5k out (…)` group on a clocked line, and one with an agy-only unclocked line, each gives an `agy …` row after the Claude rows; an unclocked line with a Claude group adds no row (matching the step's token sum).
  - `clock_run_models_single_and_none`: a one-model run has one row and no **All models**; a run whose Log lines hold no token groups has no block and no `<details>`.
  - `clock_run_json_models`: `--json` has top-level `models` (`model`, `input`, `cached`, `output`, `total`, Claude rows first, then agy, each sorted by label), absent when no tokens; `([.models[].total] | add) == .total.tokens`; every key `clock.sh compare` reads is unchanged (compare `jq 'del(.models)'` of the output with the old fixture's JSON).
  - `clock_run_comment_details`: `--comment` (default settings) holds the `<details><summary>🪙 Tokens by model (<total>)</summary>` block with the same table, before `Machine:`, and the `<!-- codeo-clock … -->` line still ends the body; `clock.sh compare --file` on that body still works (existing compare tests run on it too).
  - `clock_run_gating`: `--comment` with `clock.comment` `off` prints nothing and exits 0; with `--force`, the full body. `--chat` with `chat` `off` prints nothing; `summary`, `step` and `--force` print what plain `run` prints. Plain `run` and `--json` ignore both keys (`off` changes nothing). An invalid key makes `--chat` and `--comment` exit 1 with the `clock.sh:` line and no stdout, and does not affect plain `run` or `--json`. `--chat --comment` together: the last one given wins, as `--json`/`--comment` do today.
  Run `bash tests/run.sh clock`; the new cases fail.
- [ ] **Step 2: per-model aggregation.** In `entry`, keep each group's label and its three figures: a JSON array of `{m,i,c,o}` (numbers from `num`), appended to the row as a 13th tab-separated column (compact JSON has no tabs; escape nothing else, labels are model names). In the jq program add `groups: (.[12] | fromjson)` to each row object and, beside `total`, build `models` from the rows that are `.clock or .agy`: flatten the groups, group by `m`, sum `i`, `c`, `o`, `total = i + c + o`, sort Claude labels (anything not `agy` or starting `agy `) then agy labels, each alphabetically; omit the key when the list is empty. Add `models` to the JSON object at the top level.
- [ ] **Step 3: rendering.** A function `models_block <details|plain>` that reads `$json`: nothing when there are no models; the heading total is `[.models[].total] | add` in the existing `n` format; one row per model through `codeo_md_cell`; an **All models** row (bold) only when more than one row. `plain` prints `**🪙 Tokens by model (<total>)**`, a blank line, the table; `details` wraps the same table in `<details><summary>…</summary>` with the blank lines Markdown needs. Plain, `--chat` and default modes print the plain block after the footnote (blank line before it); `--comment` prints the `details` block there.
- [ ] **Step 4: modes and gating.** Add `--chat` (mode `chat`, output equal to `table` mode) and `--force` to `run`'s argument loop and usage line. After the dossiers are read, for `chat` and `comment` modes call `clock_settings` (validation first) and `exit 0` with no output when `CHAT == off` (chat mode) or `COMMENT == off` (comment mode) and not forced. `json` and `table` modes never call it.
- [ ] **Step 5: the header comment.** Update the `run` paragraph at the top of `clock.sh`: the new flags, the gating, `models`, the Tokens-by-model block.
- [ ] **Step 6: proof.** `bash tests/run.sh clock` exits 0, and `bash tools/shellcheck.sh` exits 0.

### Task 4: The skills

**Files:** `skills/init/SKILL.md`, `skills/plan/SKILL.md`, `skills/implement/SKILL.md`, `skills/qc/SKILL.md`, `skills/close/SKILL.md`, `tests/clock-skills.test.sh`

- [ ] **Step 1: the failing test.** In `tests/clock-skills.test.sh`:
  - For all five skills assert the table step says the output of `clock.sh table` is empty unless `clock.chat` is `step` (pin `empty unless \`clock.chat\` is \`step\``), still names `clock.sh table` exactly once, still says `own message text`, `immediately above`, `closing block`, `clock: unavailable — <` and `never an estimate`, and adds `an invalid \`clock.*\` value is shown there` (the line it prints names the key). Keep the pinned `Exits that write no time part and print no tables, and take no snapshot:` sentence and each skill's list of exits.
  - For close, replace the three pinned post commands: the one-liner is now `BODY=$(mktemp) && bash "${CLAUDE_PLUGIN_ROOT}/scripts/clock.sh" run <N> --state <s> --comment >"$BODY" && if [[ -s "$BODY" ]]; then bash "${CLAUDE_PLUGIN_ROOT}/scripts/github.sh" issue comment <N> "$BODY"; fi; rm -f "$BODY"`. Update the three fixed-string checks (`BODY=$(mktemp) && ` stays; `issue comment <N> "$BODY"; fi; rm -f "$BODY"` replaces the old tail; the count of `github.sh" issue comment <N> "$BODY"` stays 3). Add, per end, a pinned `clock.sh" run <N> --state <s> --chat` that appears exactly once, sits in the same region as that end's post (merged between steps 15 and 16; stashed after `**Stash** parks`; abandoned after `**Closed unmerged**`), and is followed within three lines by `own message text`. Add pins for the sentences "a skipped post under \`clock.comment: off\` is not a failure" and "the workflow summary is printed immediately above the closing block, after the step table".
  Run `bash tests/run.sh clock-skills`; it fails.
- [ ] **Step 2: the four step skills** (`init`, `plan`, `implement`, `qc`). At each skill's table step (the sentence that begins "…prints the output of `bash … clock.sh table …`, the tables copied into your own message text…"), reword it so it reads: prints the output of `clock.sh table …`, which is empty unless `clock.chat` is `step`; when it is not empty, copy it into your own message text (not left in the tool output, which the chat collapses) immediately above the closing block; when `clock.sh` could not run or stopped on an invalid `clock.*` value, print `clock: unavailable — <the one line it printed>` in its place (the line names the key; an invalid value is shown there); a Log line written then still ends with its time part, because `snap` and `log` read no setting, and ` · time: unavailable` only when `snap` or `log` itself failed. Keep every other sentence of the step, including the `rm -f` and the list of exits without a clock. `init` and `plan` have their own wording for the snapshot's `<N>`; do not touch it.
- [ ] **Step 3: `close`.** The same reword at its table step (line ~359 today). At each of the three ends, directly after the post one-liner: replace the one-liner with the guarded form from Step 1 and add: "A skipped post under `clock.comment: off` is not a failure: the body is empty, nothing is posted and the close carries on." (close-21 still applies to a failed `run` or post.) Then add the chat print: "Then print the output of `bash "${CLAUDE_PLUGIN_ROOT}/scripts/clock.sh" run <N> --state <s> --chat` in your own message text, which is empty when `clock.chat` is `off`; the workflow summary is printed immediately above the closing block, after the step table. A failed `run` is reported with its one line and never stops the close." Only the three ends print it; the other exits (waiting on a merge, a send-back) print the step table alone.
- [ ] **Step 4: proof.** `bash tests/run.sh clock-skills` exits 0, and `bash tests/run.sh skill` exits 0 (the other skill tests read the same files).

### Task 5: The documentation

**Files:** `docs/clock.md`, `docs/handoff.md`, `docs/first-workflow.md`

- [ ] **Step 1: the failing check.** Add to `tests/clock-skills.test.sh` fixed-string checks for `docs/clock.md`: a `## The settings` heading, `clock.comment: "off"` with the words `compare` and `--file`, `Tokens by model`, `--force`, and the contents row for the new section; run `bash tests/run.sh clock-skills`; it fails.
- [ ] **Step 2: `docs/clock.md`.**
  - Intro and **Contents**: a step prints the tables only when asked; add `The settings` (anchor `#the-settings`) after "What the clock measures".
  - **The settings** (new): the table of the three keys with values and defaults, what each prints or posts, the validation error, `--force`, and "recording is never affected": `snap`, `log` and the Log line ignore them. Say that `clock.comment: "off"` leaves no `<!-- codeo-clock -->` record on the issue, so `clock.sh compare` without `--file` skips it, and how to build the body by hand (`run <N> --comment --force`).
  - **The step tables**: rewrite for the compact table (the four-line example above, the `❓ Unmeasured` column, the `stepTokens` model table, the agy row label rule kept verbatim), say the step prints it only under `clock.chat` `step`, and that `clock.sh table --force` prints it for manual inspection; remove the shares, bars and the old example.
  - **The workflow total** and **`clock.sh run`**: the Tokens-by-model block (plain in chat, `<details>` in the comment), `models` in the JSON and the record, `--chat`, `--force`, which modes are gated, one example output with the block, the single-model and no-token rules.
  - **Exits without a clock**, **Limits**: only where they say "prints two tables"; the lists of exits are unchanged. The mermaid diagram at the end gets the gate (`clock.sh table` → "compact table, only when clock.chat is step").
- [ ] **Step 3: `docs/handoff.md`** (the bullet "The clock tables go above the rule"): the tables are printed above the block only when `clock.chat` is `step`; `/codeo:close` also prints the workflow summary there at its three ends; the block is still the last thing printed. **`docs/first-workflow.md`** (the sentence at line ~118): the five clock steps print a compact time row only when `clock.chat` is `step`, and `/codeo:close` prints the workflow summary once ([the clock](clock.md)).
- [ ] **Step 4: proof.** `bash tests/run.sh clock-skills` exits 0, and `bash tests/run.sh readme` exits 0 (it checks relative links and anchors in the pages it guards, including the new `#the-settings`).

### Task 6: The changelog entry

**Files:** `changelog.d/463.md` (new; create the directory if absent)

- [ ] **Step 1: the failing check.** `bash tools/changelog.sh cat` prints no line mentioning `#463`.
- [ ] **Step 2: write it.** Header lines, then a blank line, then the bullets: `Config schema: 1 (adds the optional clock.chat, clock.comment and clock.stepTokens keys; a config without them is unchanged)`; `Shared state: the clock comment record gains a top-level models list (per-model tokens); a record without it is read as before, and an issue closed with clock.comment off has no record, so clock.sh compare skips it unless given --file`; `Safe to bump mid-workflow: yes — a workflow in flight prints no per-step clock tables after the bump, and its Log lines are unchanged`. Bullets: the three keys and their defaults; the compact step table; the Tokens-by-model block in the close summary and comment; `--chat` and `--force` (#463).
- [ ] **Step 3: proof.** `bash tools/changelog.sh cat` prints the bullets with `(#463)`, and `bash tests/run.sh changelog` exits 0.

### Task 7: Whole-suite proof

- [ ] **Step 1:** `bash tests/run.sh` exits 0.
- [ ] **Step 2:** `bash tools/shellcheck.sh` exits 0.
- [ ] **Step 3:** by hand, in a scratch repository with `{"clock":{"chat":"step","stepTokens":true}}`, run `bash scripts/clock.sh table --force tests/fixtures/clock/snap-known.json` and `bash scripts/clock.sh run 123 --dir tests/fixtures/clock/dossiers/<a fixture> --comment`, and read both outputs against the examples under "The output, as it must read" above. A difference is a failing task, not a note.

## Round 2 (after `qc.md` round 1)

Tasks 1-7 are built. Tasks 8-11 answer QC's findings F1-F6 and run in order, in the issue's own checkout (no shared environment). F1 is blocking; F2-F6 are non-blocking and ride along. `docs/skills.md` is edited beside #457 (Q5 A): only the clock clause in five Writes bullets changes.

### Task 8: `docs/skills.md`: the clock clauses (F1)

**Files:** `docs/skills.md`, `tests/clock-skills.test.sh`

- [ ] **Step 1: the failing check.** In `tests/clock-skills.test.sh` add fixed-string checks on `docs/skills.md`: the four sentences "and the time and token tables are printed above its closing block, not written to a file" are gone (exit 1 on `grep -F` of that phrase), and each of the init, plan, implement and qc bullets holds `the compact clock table is printed above its closing block only when \`clock.chat\` is \`step\`` ; close's bullet no longer holds "the clock tables are printed above its closing block on every exit" and holds `unless \`clock.comment\` is \`off\``. Run `bash tests/run.sh clock-skills`; the new cases fail.
- [ ] **Step 2: init, plan, implement, qc bullets** (lines ~83, 121, 158, 193): replace "and the time and token tables are printed above its closing block, not written to a file" with "and, only when `clock.chat` is `step`, the compact clock table is printed above its closing block, not written to a file". Nothing else on the page changes (Q5 A).
- [ ] **Step 3: close bullet** (line ~231): replace "the clock tables are printed above its closing block on every exit" with "the compact clock table is printed above its closing block when `clock.chat` is `step`", and "it posts the workflow total as one comment on the issue" with "it prints the workflow summary unless `clock.chat` is `off` and posts the workflow total as one comment on the issue unless `clock.comment` is `off`" (links to `clock.md#the-settings` and `clock.md#the-workflow-total` kept).
- [ ] **Step 4: proof.** `bash tests/run.sh clock-skills` exits 0, and `bash tests/run.sh readme` exits 0 (links and anchors).

### Task 9: The remaining wording (F2, F3, F4, F5)

**Files:** `docs/benchmark-issue.md`, `docs/clock.md`, `docs/first-workflow.md`, `docs/configuration.md`, `skills/plan/SKILL.md`, `skills/implement/SKILL.md`, `skills/init/SKILL.md`, `skills/qc/SKILL.md`, `skills/close/SKILL.md`, `tests/clock-skills.test.sh`

- [ ] **Step 1: the failing checks** in `tests/clock-skills.test.sh` (fixed strings): `docs/benchmark-issue.md` step 4 holds `clock.comment` and `summary` and `--force`; `docs/clock.md`'s benchmark section holds the same; `docs/first-workflow.md` holds `unless \`clock.chat\` is \`off\``; `docs/configuration.md`'s `clock.comment` row holds `clock.sh: clock.comment must be off or summary`; and in each of the five skills the question-stop sentence ("…and the tables are printed (step N says where) above what the stop prints", and close's "and print the tables") no longer holds the bare words `the tables are printed` / `print the tables` but names the gate (`when \`clock.chat\` is \`step\``). Run `bash tests/run.sh clock-skills`; they fail.
- [ ] **Step 2: F2.** `docs/benchmark-issue.md` step 4 and `docs/clock.md` (the benchmark section): close posts the record only while `clock.comment` is `summary`; a project with `clock.comment: off` keeps it at `summary` for the run, or posts `clock.sh run <N> --state <s> --comment --force` by hand.
- [ ] **Step 3: F3.** In the five skills, the sentence about a question or overlap stop writing a Log line and printing the tables: say the compact table is printed there only when `clock.chat` is `step`. Do not touch the table-step sentence that was already made conditional.
- [ ] **Step 4: F4, F5.** `docs/first-workflow.md` (~118): "`/codeo:close` prints the workflow summary once, unless `clock.chat` is `off`". `docs/configuration.md`, the `clock.comment` row: add that anything else makes `clock.sh` stop with `clock.sh: clock.comment must be off or summary`, as the `clock.chat` row does.
- [ ] **Step 5: proof.** `bash tests/run.sh clock-skills`, `bash tests/run.sh readme` and `bash tests/run.sh skill` exit 0.

### Task 10: An empty token list prints no model table (F6)

**Files:** `scripts/clock.sh`, `tests/clock.test.sh`

- [ ] **Step 1: the failing test.** In `tests/clock.test.sh` (a case named `clock_table_stepTokens_no_rows`): a snapshot whose `tokens` is `[]`, with `clock.chat` `step` and `clock.stepTokens` `true`, prints the four-line table and nothing after it (no blank line, no token header). Run `bash tests/run.sh clock`; it fails.
- [ ] **Step 2: the fix.** In the `table` verb (the token-table block, `scripts/clock.sh` ~395-410), print the blank line and the header only when `$rows` is non-empty (read the first line of the `jq` output before printing the header).
- [ ] **Step 3: proof.** `bash tests/run.sh clock` and `bash tools/shellcheck.sh` exit 0.

### Task 11: Whole-suite proof

- [ ] **Step 1:** `bash tests/run.sh` exits 0 except for `review.test.sh`'s `run_repo_context_fails_closed_when_a_header_file_cannot_be_removed` (exit 127 for 15), which fails the same way on a clean `origin/main` and is not this change's.
- [ ] **Step 2:** `bash tools/shellcheck.sh` exits 0.
- [ ] **Step 3:** `grep -rn "time and token tables\|clock tables are printed" docs/ skills/` prints nothing.

## Round 3 (after `qc.md` round 2)

Tasks 1-11 are built. Tasks 12-14 answer QC round 2's findings F7-F10 and run in order, in the issue's own checkout (no shared environment). F7 is blocking; F8-F10 are non-blocking and ride along. No other workflow in flight names `docs/skills-inventory.md` or its pin (`inflight.sh --except 463`: #455, #456, #457).

### Task 12: `docs/skills-inventory.md`: rule close-20 (F7)

**Files:** `docs/skills-inventory.md`, `tests/fixtures/skills-inventory.rules.sha256`, `tests/clock-skills.test.sh`

- [ ] **Step 1: the failing check.** In `tests/clock-skills.test.sh` add fixed-string checks on the `[close-20]` line of `docs/skills-inventory.md` (capture the line with `grep -F -- '- [close-20] '` into a variable, then grep a here-string, never `grep | grep -q`): it holds `clock.sh run <N> --comment`, `only when the body is not empty`, `` `clock.comment` is `off` ``, `clock.sh run <N> --chat` and `` `clock.chat` is `off` ``. Run `bash tests/run.sh clock-skills`; the new cases fail.
- [ ] **Step 2: the rule.** Replace the `[close-20]` bullet, on one line, with:
  `- [close-20] At each of the workflow's three ends (after the merged close's step 15 and before step 16, at the end of a completed stash, and at the end of a completed abandon) the workflow's total is built once with `clock.sh run <N> --comment` and posted with `github.sh issue comment` only when the body is not empty: when `clock.comment` is `off` the body is empty, nothing is posted and that is not a failure. The workflow summary (`clock.sh run <N> --chat`) is then printed above the closing block, and is empty when `clock.chat` is `off`. A re-run that reaches the end again posts a new comment and the earlier one stands.`
  The blank line after the bullet stays. `[close-21]` and every other rule are unchanged.
- [ ] **Step 3: re-pin.** `bash tests/inventory.test.sh --update`. `git diff --stat tests/fixtures/skills-inventory.rules.sha256` shows one line changed (the `close-20` line). The commit message explains the rule change, as the check asks.
- [ ] **Step 4: proof.** `bash tests/run.sh clock-skills`, `bash tests/run.sh inventory`, `bash tests/run.sh inventory-pin` and `bash tests/run.sh skills` exit 0.

### Task 13: The remaining wording and the stricter arguments (F8, F9, F10)

**Files:** `docs/clock.md`, `changelog.d/463.md`, `tests/clock.test.sh`, `tests/clock-skills.test.sh`

- [ ] **Step 1: the failing checks.** In `tests/clock-skills.test.sh`: `docs/clock.md` no longer holds `print nothing when their key says off` and holds `` `clock.sh table` prints only when `clock.chat` is `step` ``; it holds `An empty` together with `the defaults` in the settings section; `changelog.d/463.md` holds `extra argument`. In `tests/clock.test.sh`, two cases that pass today and pin what the code does: `clock_log_rejects_extra_argument` (`clock.sh log <snapshot> extra` and `clock.sh table <snapshot> extra` exit 1 with a `clock.sh: usage:` line and no other output) and `clock_settings_empty_config_is_defaults` (an empty `.codeo/config.json`: `clock.sh table <snapshot>` exits 0 and prints nothing; `--force` prints the four-line table). Run `bash tests/run.sh clock-skills`; the wording cases fail.
- [ ] **Step 2: F8.** `docs/clock.md`, The settings (~line 65): replace "`clock.sh table`, `clock.sh run --chat` and `clock.sh run --comment` print nothing when their key says off" with "`clock.sh table` prints only when `clock.chat` is `step`; `clock.sh run --chat` prints nothing when `clock.chat` is `off`, and `clock.sh run --comment` prints nothing when `clock.comment` is `off`". The rest of the sentence stays.
- [ ] **Step 3: F10.** Same section, beside the sentence on invalid values: "A missing `.codeo/config.json` means the defaults, and so does an empty one. A file that is not a JSON object ends the call with `clock.sh: invalid JSON in <path>`." Check the exact error text against `clock_settings` in `scripts/clock.sh` before writing it.
- [ ] **Step 4: F9.** `changelog.d/463.md`: one more bullet, in the file's existing style and with no `## ` in it: "`clock.sh log` and `clock.sh table` stop with a usage line on an extra argument; they ignored it before (#463)." No code change: the stricter parsing stays.
- [ ] **Step 5: proof.** `bash tests/run.sh clock`, `bash tests/run.sh clock-skills`, `bash tests/run.sh readme`, `bash tests/run.sh release` and `bash tests/run.sh pipefail-safe` exit 0.

### Task 14: Whole-suite proof

- [ ] **Step 1:** `bash tests/run.sh` exits 0 except for `review.test.sh`'s `run_repo_context_fails_closed_when_a_header_file_cannot_be_removed` (exit 127 for 15), which fails the same way on a clean `origin/main` and is not this change's.
- [ ] **Step 2:** `bash tools/shellcheck.sh` exits 0.
- [ ] **Step 3: the sweep.** `grep -rnE "total is posted once|print nothing when their key says off" docs/ skills/ README.md` prints nothing outside `docs/plans/`.

| QC finding (round 2) | Task |
|---|---|
| F7 `docs/skills-inventory.md` [close-20] says close always posts (blocking) | 12 |
| F8 `docs/clock.md` says `table` is silent only under `off` | 13 |
| F9 `log`/`table` reject extra arguments, unrecorded | 13 |
| F10 empty config reads as the defaults, undocumented | 13 |

## Acceptance criteria → tasks

| Criterion (issue) | Task |
|---|---|
| keys supported, registered, documented, invalid values fail with `clock.sh:` | 1, 2 |
| `clock.sh table`: compact table, `❓ Unmeasured` only when present, tokens only with `stepTokens`, silent unless `step` or `--force`, Log recording untouched | 2 |
| `run --comment`: `<details>` per-model table, agy rows, single model, no tokens, `compare` intact | 3 |
| `/codeo:close` respects `clock.chat` and `clock.comment` | 3, 4 |
| docs, skills and both clock tests updated; `bash tests/run.sh`, `bash tools/shellcheck.sh` pass | 4, 5, 6, 7 |

| QC finding (round 1) | Task |
|---|---|
| F1 `docs/skills.md` stale (blocking) | 8 |
| F2 benchmark recipe ignores `clock.comment: off` | 9 |
| F3 leftover "print the tables" in the skills | 9 |
| F4 `first-workflow.md` misses `off` | 9 |
| F5 `clock.comment` row has no error text | 9 |
| F6 empty token table header | 10 |
