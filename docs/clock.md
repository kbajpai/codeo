# The clock

> **Status:** current. `scripts/clock.sh` reads a Claude Code session's transcript (or agy's, under agy mode) and says where a skill's time went; this page is the authority on its buckets, its tables, the Log time part, the workflow total and the machine comparison.

Every codeo step that does the work (`/codeo:init`, `/codeo:plan`, `/codeo:implement`, `/codeo:qc`, `/codeo:close`) takes one clock snapshot of its own invocation and appends the time to its `## Log` line. It prints a compact table above its closing block only when `clock.chat` is `step`. `/codeo:close` prints the whole workflow's summary once and posts it on the issue, each as the [settings](#the-settings) allow. The same figures, from machines of different kinds, can be put side by side.

## Contents

| Section | What it covers |
|---|---|
| [What the clock measures](#what-the-clock-measures) | The five buckets and how a tool call or a gap is sorted |
| [The settings](#the-settings) | `clock.chat`, `clock.comment` and `clock.stepTokens`: what is printed and posted, and what is always recorded |
| [The step tables](#the-step-tables) | The compact table printed above the closing block when `clock.chat` is `step` |
| [The Log time part](#the-log-time-part) | The format appended to a Log line, `time: unavailable`, the machine tag |
| [The workflow total](#the-workflow-total) | The summary `/codeo:close` prints and the comment it posts at the end of a workflow |
| [`clock.sh run`](#clocksh-run) | One run's totals from the dossiers |
| [The machine comparison](#the-machine-comparison) | `clock.sh compare`, one column per machine |
| [The benchmark issue](#the-benchmark-issue) | A fixed task for comparing machines |
| [Exits without a clock](#exits-without-a-clock) | The exits that write no time part and take no snapshot, skill by skill |
| [Unmeasured buckets](#unmeasured-buckets) | When a bucket cannot be measured, and how it reads |
| [Limits](#limits) | What the figures are not |
| [Platforms](#platforms) | Linux, macOS, WSL and the DGX Spark |
| [Environment variables](#environment-variables) | `CODEO_CLOCK_NOW`, `CODEO_HOST_RECORD`, `CLAUDE_CODE_SESSION_ID`, `CLAUDE_CONFIG_DIR` |
| [How a figure travels](#how-a-figure-travels) | From the transcript to the comparison |

## What the clock measures

`clock.sh snap <skill>` partitions the wall time from the skill's invocation to the snapshot into five buckets. Every second lands in exactly one, so the five add up to the snapshot's wall time (the snapshot ends right before the Log line; see Limits).

| Bucket | What it holds |
|---|---|
| Model | Request time: from a request's start to the last assistant entry of that request; also the time waiting on a subagent (an `Agent` or `Task` call) or on a background task |
| Tools | A tool call, from its `tool_use` entry to its matching `tool_result`, except what is network |
| Network | A tool call that is a network command, or has a network segment (below), and the MCP and `WebFetch` calls |
| Engineer | The engineer's wait: a gap that ends at a message the engineer typed, or a tool call held at a permission prompt that the engineer answered |
| Idle | Any other gap of more than 60 seconds |

How a tool call is sorted:

- **Network** when any segment of a Bash command is `gh`, `scripts/github.sh` (any path ending in `github.sh`, also run through `bash`), `curl`, `wget`, or `git push`, `git fetch`, `git pull`, `git clone` or `git ls-remote`, also as `git -C <path> push` and the like. The command is split into segments at `&&`, `||`, `;`, a pipe, `&`, a newline, `$( )` and backticks; separators inside quotes do not split. The segments cannot be timed apart, so the whole call's time goes to Network. A tool call named `mcp__*` (an MCP tool) and a `WebFetch` call are Network too.
- **Engineer** when the tool call's result records that the engineer answered a permission prompt for it. This comes first: a network command held at a prompt the engineer answered counts as engineer time.
- **Model** for `Agent`, `Task`, `TaskOutput` and `BashOutput` calls.
- **Tools** for every other call.

How a gap is sorted. A gap is the time between two measured intervals (a request or a tool call):

- The last classifying entry in the gap decides the whole gap, however long it is: a message the engineer typed makes it engineer wait, and a hand-back from a peer or a task notification makes it model time. A typed message followed by a task notification in the same gap gives model time.
- Otherwise a gap of more than 60 seconds is idle, and a gap of 60 seconds or less (exactly 60 included) joins the interval before it.
- Other entries (system lines, attachments, skill text) neither cut nor classify a gap.

Calls that overlap, such as parallel tool calls, are counted once, to whichever started first. A tool call with no result runs to the next entry that is not part of the same request, or to the end of the snapshot. Subagent transcripts add no wall time of their own: they only add token rows.

## The settings

Three optional keys under `clock` in `.codeo/config.json` decide what the clock prints in chat and posts on the issue. They are listed with the other keys in [the configuration reference](configuration.md).

| Key | Values | Default | What it does |
|---|---|---|---|
| `clock.chat` | `off`, `summary`, `step` | `summary` | `off` prints no clock table, at a step or at `/codeo:close`. `summary` prints nothing at a step and the workflow summary once at `/codeo:close`. `step` also prints the compact table above each step's closing block |
| `clock.comment` | `off`, `summary` | `summary` | `summary` posts the workflow total, with its Tokens-by-model block, on the issue at `/codeo:close`. `off` posts nothing |
| `clock.stepTokens` | `true`, `false` | `false` | `true` adds the per-model token table under the compact step table. It matters only when `clock.chat` is `step` |

A project that sets nothing therefore prints nothing about the clock at a step, prints the workflow summary once at `/codeo:close` and posts it.

`clock.sh` reads the keys and decides; the skills never do. `clock.sh table` prints only when `clock.chat` is `step`; `clock.sh run --chat` prints nothing when `clock.chat` is `off`, and `clock.sh run --comment` prints nothing when `clock.comment` is `off`, and the skill posts the comment only when the body is not empty. `--force` overrides the gate: `clock.sh table <snapshot> --force` and `clock.sh run <N> --chat --force` or `--comment --force` print whatever the keys say. Plain `clock.sh run <N>` and `--json` never read the keys.

A missing `.codeo/config.json` means the defaults. An empty one does too. A file that is not a JSON object ends the call with `clock.sh: invalid JSON in <path>: not an object`, and a file that is not valid JSON with `clock.sh: invalid JSON in <path>`.

A value outside the table ends the call with one line and exit 1, before any output, whatever `--force` says:

```
clock.sh: clock.chat must be off, summary or step, got "stp"
clock.sh: clock.comment must be off or summary, got "step"
clock.sh: clock.stepTokens must be true or false, got "yes"
```

A config file that is not valid JSON, or a `clock` that is not an object, fails the same way. All three keys are checked each time any of them is read. A skill that gets a non-zero exit prints `clock: unavailable — <the one line it printed>` whatever `clock.chat` says, so a bad value shows in chat.

Recording is never affected. `clock.sh snap`, `clock.sh log` and the `## Log` line read no `clock.*` key: every step takes its snapshot and writes the time part, and `clock.sh run` sums them, whatever the keys say.

With `clock.comment: "off"` nothing is posted at `/codeo:close`, so the issue has no `<!-- codeo-clock -->` record, and `clock.sh compare` without `--file` skips that issue. To put the figures into the comparison anyway, build the body by hand with `clock.sh run <N> --comment --force` and post it on the issue.

## The step tables

Each of the five skills takes its snapshot for the Log line, and prints a table from it (`clock.sh table`) only when `clock.chat` is `step`. With `off` or `summary` the call prints nothing; `clock.sh table <snapshot> --force` prints the table anyway, for manual inspection.

**The compact table.** Four lines with no blank line inside: a heading with the skill, the wall time and the total tokens, then one table with a column per bucket and a single row of times. An `❓ Unmeasured` column appears only when there is a remainder to show, with its time in the row, and an unmeasured bucket reads `unmeasured` in its cell. There are no shares and no bars.

**Tokens.** With `clock.stepTokens` `true`, a blank line and a model table follow: one row per model for the main thread, one row per model for the subagents (marked `(subagents)`), one row per agy model (below) and a bold All models row, which includes the agy rows. The All models row appears only when there is more than one row. The columns are input (fresh), cached and output tokens and their total, rounded (`14k`, `1.2M`). Tokens are counted as `scripts/usage.sh` counts them. There is no money in either table: a price changes, a time and a token count do not.

**agy rows.** Each headless agy run that [`review.sh run` recorded](review-engine.md#what-is-recorded-of-a-run) for this session, inside the snapshot's window, adds to one row per agy model, after the subagents rows. The row's label is `agy <model>` (`agy` when no model is known; characters of the model outside `[A-Za-z0-9._:/-]` become `_`, and at most 64 characters are kept) followed by `(<n> run|runs, <m>m <ss>s)`: how many runs it sums and the agy seconds they took, shown beside the tokens and nowhere else. The five columns are the Claude rows' columns, filled like this: input is agy's `input_tokens`, cached is its `cache_read_tokens`, output is its `output_tokens`, and the total is the three added. agy's `input_tokens` does not contain the cache reads, and its own `total_tokens` leaves them out, which is why the total is not agy's (the check is recorded in [`tests/fixtures/agy/cache-result.txt`](../tests/fixtures/agy/cache-result.txt)). `thinking_tokens` is already part of the output, so the Log line shows it and nothing adds it. In `snap`'s JSON each agy row has `scope: "agy"` and the extra fields `thinking`, `duration` and `runs`.

With `clock.chat` `step`:

```
**⏱️ `/codeo:qc` · 12m 35s** · 🪙 **190k**
| 🧠 Model | 🛠️ Tools | 🌐 Network | 🙋 Engineer | 💤 Idle |
|--:|--:|--:|--:|--:|
| 4m 12s | 1m 05s | 0m 38s | 6m 40s | 0m 00s |
```

With `clock.stepTokens` `true` as well:

```
**⏱️ `/codeo:qc` · 12m 35s** · 🪙 **190k**
| 🧠 Model | 🛠️ Tools | 🌐 Network | 🙋 Engineer | 💤 Idle |
|--:|--:|--:|--:|--:|
| 4m 12s | 1m 05s | 0m 38s | 6m 40s | 0m 00s |

| Model | Input | Cached | Output | Total |
|---|--:|--:|--:|--:|
| opus-5-5 | 14k | 110k | 1k | 125k |
| sonnet-5-5 (subagents) | 22k | 40k | 3k | 65k |
| **All models** | **36k** | **150k** | **4k** | **190k** |
```

A snapshot with an unmeasured model bucket:

```
**⏱️ `/codeo:qc` · 1m 40s** · 🪙 **1.5M**
| 🧠 Model | 🛠️ Tools | 🌐 Network | 🙋 Engineer | 💤 Idle | ❓ Unmeasured |
|--:|--:|--:|--:|--:|--:|
| unmeasured | 0m 10s | 0m 10s | 0m 30s | 0m 00s | 0m 50s |
```

When `clock.sh` cannot run, the skill prints `clock: unavailable — <the one line it printed>` in place of the table, whatever `clock.chat` says.

## The Log time part

`clock.sh log` prints the part a skill appends to its `## Log` line, right after the cost:

```
- 2026-03-04 — Plan written · cost: codeo 1.0.14 · 14m · fable-5-2 96k in + 1.2M cached / 18k out · time: model 4m12s · tools 1m05s · network 0m38s · engineer 6m40s · idle 0m00s · wall 12m35s · on linux-x86_64
```

When agy ran inside the invocation, `usage.sh` puts one group per agy model after the Claude groups: `agy <model> <in> in + <cached> cached / <out> out (<t> thinking, <m>m<ss>s, <n> run|runs)`, rounded like the Claude groups (9928 prints `10k`). A line without an agy run is exactly the line without this group. When the agy records cannot be read, `usage.sh` prints `usage.sh: the agy runs could not be read; the agy rows are left out` on stderr and prints the line without the agy groups; it does not stop.

```
- 2026-03-04 — Tests written · cost: codeo 1.0.14 · 14m · fable-5-2 96k in + 1.2M cached / 18k out · agy gemini-4-neon-high 15k in + 18k cached / 5k out (1k thinking, 1m04s, 2 runs) · time: model 4m12s · tools 1m05s · network 0m38s · engineer 6m40s · idle 0m00s · wall 12m35s · on linux-x86_64
```

A snapshot whose model time is unmeasured reads ` · time: model unmeasured · tools 0m10s · network 0m10s · engineer 0m30s · idle 0m00s · unmeasured 0m50s · wall 1m40s · on linux-x86_64`.

The time part is ` · time: ` and the five buckets in the order model, tools, network, engineer, idle, then ` · wall <time>` and ` · on <tag>`. Durations are `<minutes>m<seconds>s`, the minutes passing 59 when they must.

- **Unavailable.** When `clock.sh` cannot run, the line ends ` · time: unavailable`, never an estimate. A line like that is not counted by `clock.sh run`.
- **Unmeasured.** A bucket the snapshot could not measure reads `unmeasured`, and ` · unmeasured <time>` (the time that bucket would hold) comes before `wall`. See [unmeasured buckets](#unmeasured-buckets).
- **The machine tag** is `<os>-<arch>` in lower case, from the host record the container or sandbox was created with (the one `/codeo:meta` shows). `<os>` is the OS family: `wsl1` or `wsl2` when the recorded OS carries a WSL marker, `macos` for macOS, `linux` for anything else (Ubuntu, DGX OS and the like: the distribution is not part of the tag). `<arch>` is the recorded architecture. Without a readable record, or without an OS or architecture in it, the tag is `unrecorded`. Examples: `linux-x86_64`, `macos-arm64`, `wsl2-x86_64`.

[The dossier](dossier.md#the-shape-of-a-file) and [the hand-off protocol](handoff.md#who-owns-what) have the rule for the Log line itself.

## The workflow total

When a workflow ends, `/codeo:close` prints the whole workflow's time and tokens once (`clock.sh run <N> --chat`) and posts them as one comment on the issue (`clock.sh run <N> --comment`), each as [the settings](#the-settings) allow. It does so at three ends: a merged close, an abandon and a stash. The comment is posted only when its body is not empty. Posting it never stops the close: a failed `run` or post is reported with the body, so the engineer can post it by hand.

The comment holds:

- a table headed `🏁 Workflow total: #<N> · <state>` (`merged`, `abandoned` or `stashed`), a row per step whose dossier has at least one Log entry and a bold Total row, with the five buckets, the wall time and the tokens;
- when any tokens were recorded, a `🪙 Tokens by model (<total>)` table inside `<details>`, one row per model with its input, cached and output tokens and total, and a bold All models row when there is more than one model;
- a `Machine: <label>` line, the label being the host's name, OS, CPUs, memory and engine from the host record;
- the same figures as one line of JSON in an HTML comment, `<!-- codeo-clock {...} -->`, which `clock.sh compare` reads back. The JSON carries the per-model sums as `models`; `compare` reads only the fields it needs, so a record with or without `models` compares the same.

In chat the summary is the workflow table and its footnote followed by the same Tokens-by-model table, plain, with no `<details>` tags. A single model gives one row and no All models row; no recorded tokens gives no block.

The post-merge phase of close (the steps after the merge is proved) is recorded on its own PR comment line and is not in the total, because nothing is committed after the merge: the total reads the Log lines of the archived dossier. A re-run of `/codeo:close` that reaches the end again posts a new comment that carries the steps as they now stand. The earlier comment stands, and the newest is the one `compare` reads.

## `clock.sh run`

```
bash "${CLAUDE_PLUGIN_ROOT}/scripts/clock.sh" run <N> [--dir <path>] [--state merged|abandoned|stashed] [--json | --comment | --chat] [--force]
```

It reads the `## Log` entries of `init.md`, `plan.md`, `implement.md`, `qc.md` and `close.md` under `.codeo/<N>/` (else `.codeo/done/<N>/`, or `--dir`), and sums them per step. A missing file is a step with no row. Send-back rounds are more entries of the same step and are summed. The state defaults to `in progress`.

- **Modes.** With none of the flags, `run` prints the workflow table. `--chat` prints the same, and `--comment` prints the comment body above. Of `--json`, `--comment` and `--chat` the last one given wins. `--chat` and `--comment` print nothing when `clock.chat` or `clock.comment` is `off`; `--force` prints regardless. Plain `run` and `--json` are never gated and read no key. An invalid `clock.*` value exits 1 with one line, even with `--force` ([the settings](#the-settings)).

- A dossier pruned from `main` has no `.codeo/done/<N>/` to read; `clock.sh run <N>` then reports that, so keep the numbers you want by running it before the prune.
- An entry with no time part has no clock: it is left out of every sum, never counted as zero. A step whose entries all lack one prints `no clock`; a step with both counts the clocked ones and a footnote says how many Log lines were not counted.
- A bucket that is `unmeasured` in a counted entry is `unmeasured` in its step and in the Total.
- Tokens are the sum of every model group's fresh, cached and output figures in the Log line, the agy groups included. They are the rounded figures the line recorded, so the sums are approximate.
- A line with no clock still adds its tokens when every group on it is an agy group, which is the shape of init's `context map by agy` line (written with `usage.sh init --agy-only`). The line stays `unclocked`, and `--json` counts it in `agyLines` (a field present only when it is above 0), on its step and in the total. An unclocked line that also has Claude groups, such as implement's `spec tests by agy` line, adds nothing: the step's final clocked line already holds those runs. A step whose only lines are unclocked agy lines prints `no clock` in every cell of its table row, the Tokens cell included; its tokens are in the `--json` step and in the Total. The Total row prints its tokens only when something in the run is clocked.
- The footnote reads `N Log line(s) had no clock and are not counted.`; when some of those lines were agy-only lines, it reads `N Log line(s) had no clock and are not counted, except the agy tokens on K of them.`
- **Tokens by model.** The model groups of every counted entry, and of the agy-only unclocked lines, are summed per model label from the rounded Log figures. The table ends the default output, `--chat` and `--comment` (in `<details>` in the comment, after the footnote and before the `Machine:` line), headed `🪙 Tokens by model (<total>)`. A single model gives one row and no All models row; no recorded tokens gives no block at all.
- `--json` prints one JSON object (the issue, the state, the machine, the tags of the counted entries, a figure set per step and the total, seconds as integers, `null` for unmeasured) and, when tokens were recorded, a top-level `models` list of `{model, input, cached, output, total}`: Claude models first, then agy, each sorted by label. `--comment` prints the comment body described above.

```
**🏁 Workflow total: #244 · merged**

| Step | 🧠 Model | 🛠️ Tools | 🌐 Network | 🙋 Engineer | 💤 Idle | ⏱️ Wall | 🪙 Tokens |
|---|--:|--:|--:|--:|--:|--:|--:|
| init | 0m 20s | 0m 05s | 0m 15s | 0m 30s | 0m 00s | 1m 10s | 16k |
| plan | 6m 10s | 0m 40s | 0m 20s | 9m 00s | 0m 00s | 16m 10s | 95k |
| implement | 18m 00s | 7m 30s | 1m 10s | 2m 00s | 0m 20s | 29m 00s | 1.4M |
| qc | 4m 12s | 1m 05s | 0m 38s | 6m 40s | 0m 00s | 12m 35s | 125k |
| close | 1m 30s | 0m 20s | 3m 10s | 4m 00s | 0m 00s | 9m 00s | 40k |
| **Total** | **30m 12s** | **9m 40s** | **5m 33s** | **22m 10s** | **0m 20s** | **67m 55s** | **1.6M** |

**🪙 Tokens by model (1.6M)**

| Model | In | Cached | Out | Total |
|---|--:|--:|--:|--:|
| fable-5-2 | 157k | 1.4M | 17k | 1.6M |
| opus-5-5 | 50k | 3k | 7k | 60k |
| **All models** | **207k** | **1.4M** | **24k** | **1.6M** |
```

The figures in this and the other examples on this page come from test fixtures, so they are not a measurement of any real run: each is the tool's own output on invented data.

## The machine comparison

```
bash "${CLAUDE_PLUGIN_ROOT}/scripts/clock.sh" compare [--label <label>] [--file <comment-file>...]
```

It compares runs across machines from the records `run --comment` posted. Without `--file` it asks `github.sh` for the issues labelled `benchmark` (or `--label`) and, for each, uses the newest comment that holds a record. With `--file`, each file is a comment body.

- One column per machine, named by the label from the host record, the columns sorted by label.
- Runs on one label are averaged per bucket, to whole seconds, and a Runs row says how many.
- A bucket that is unmeasured in any of a machine's runs is `unmeasured` for it, and so is the compared total.
- Compared: model, tools, network and their total. Engineer wait and idle depend on the person, not the machine, so they follow in a second table headed `Not compared`.
- A record with no clocked time, a run with a step that has no clocked Log entry (its missing time would pull the average down; the line names the issue and the missing steps), a run whose clocked entries were written on more than one machine (a tag in the record's `tags` other than the close machine's; `clock: <file> ran on more than one machine (#N); skipped`), or a comment with no readable record, is skipped with one line on stderr naming it. With nothing left, `compare` stops with `no clock records to compare`.

```
**🖥️ Machine comparison: 2 machine(s), 3 run(s)**

| | Bucket | Alpha | Beta\|Box |
|---|---|--:|--:|
| 🧠 | Model | 1m 41s | 3m 20s |
| 🛠️ | Tools | 0m 51s | 1m 00s |
| 🌐 | Network / GitHub | 0m 30s | unmeasured |
| | **Compared total** | **3m 02s** | **unmeasured** |
| | Runs | 2 | 1 |

**Not compared** — engineer wait and idle depend on the person, not the machine:

| | Bucket | Alpha | Beta\|Box |
|---|---|--:|--:|
| 🙋 | Engineer wait | 0m 15s | 0m 00s |
| 💤 | Idle | 0m 06s | 0m 00s |
```

## The benchmark issue

Two machines running different work cannot be compared. [The benchmark issue](benchmark-issue.md) is a fixed, throwaway task, the same on every machine. `clock.sh bench` files it with the `benchmark` label (creating the label when missing) and prints its number; `clock.sh bench --dry-run` prints the title and body and files nothing. Run the workflow on it through `/codeo:qc`, end it by abandoning (open the pull request, close it unmerged and abandon; `/codeo:close --stash` is the quick route and leaves a startable workflow; the recipe has both) so that it posts the total and merges nothing (close posts it only while `clock.comment` is `summary`: keep it at `summary` for a benchmark run, or post `bash "${CLAUDE_PLUGIN_ROOT}/scripts/clock.sh" run <N> --state <s> --comment --force` by hand), then `clock.sh compare`. Without `--file` it reads the benchmark issues through `scripts/github.sh`, so it needs a configured project (`.codeo/config.json`); outside one, give it `--file`.

## Exits without a clock

One rule: a stop that writes no Log line takes no snapshot, writes no time part and prints no table; every exit that writes a Log line takes the snapshot right before that line, always writes the time part, and prints the table from that same snapshot when `clock.chat` is `step` (`/codeo:close` also prints the workflow summary at its three ends, unless `clock.chat` is `off`). The stops that write no Log line are the whole list below, and each `SKILL.md` names its own at its table step:

- `/codeo:init`: a stop that writes no Log line (a question, gate, role-guard or lock stop before the first Log line of a start or a resume);
- `/codeo:plan`: a role-guard or lock stop;
- `/codeo:implement`: a role-guard or lock stop;
- `/codeo:qc`: a role-guard or lock stop;
- `/codeo:close`: a role-guard or lock stop.

Every other stop that writes a Log line is clocked: `/codeo:plan`'s and `/codeo:implement`'s question stops, `/codeo:init`'s resume, `/codeo:qc`'s question stop, overlap stop and step-9 stop, and `/codeo:close`'s question stop and overlap stop each take the snapshot right before the Log line, end it with the time part and print the table when `clock.chat` is `step`. The `agy` lines of `/codeo:implement` and `/codeo:init` (the spec tests and the context map) carry the cost part only: each is written inside an invocation, and the time of the first sits in that invocation's one snapshot, while the second is written after init's snapshot (see Limits). The spec-tests line carries the Claude groups and then the agy groups of the invocation; its agy runs are also in the step's final clocked line, so `clock.sh run` does not add them twice. The map line carries only the agy groups (`usage.sh init --agy-only`), because the Claude tokens since init's invocation are in init's own clocked line; `clock.sh run` adds those agy tokens, since no clocked line holds them.

The time of an exit without a clock is lost. It appears in no Log line, no table and no workflow total: such an exit ends before a snapshot is taken, and the next invocation of a skill measures from its own start, so the interval before it belongs to no one. `clock.sh run` leaves an entry with no time part out of every sum.

## Unmeasured buckets

A bucket is `unmeasured` when the transcript cannot show it, and it is never printed as zero:

- **No request timestamps.** A transcript with no api-request entries cannot say when each request began, so the model bucket is `unmeasured`. The time that bucket would hold, taken from the user entry before each response, is reported as the unmeasured remainder; the other buckets are unaffected.
- **A resumed session with no invocation marker.** The start of a snapshot is the latest invocation of the skill in the session's transcript. A session resumed from another one has none; `clock.sh snap` then needs `--since <ISO-8601>` (a time with `Z`, or a `±HH:MM` or `±HHMM` offset) with the time the invocation began. A `--since` that is not ISO-8601 stops `clock.sh snap` with `clock.sh: --since is not an ISO-8601 time: <value>` (exit 1); an offset is read as the instant it names. Without it, it stops and the Log line reads `time: unavailable`.

## Limits

- The token figures in a Log line are rounded (`14k`, `1.2M`), so what `clock.sh run` sums from Log lines is approximate. The tables printed by a step use the exact counts, rounded only for display.
- A Bash command is sorted as a whole, by its text: a call with any network segment counts whole as Network, so a slow non-network step chained with a network one is over-counted as Network. A heredoc body line that starts like a network command counts as network too.
- Hosts that share one `<os>-<arch>` machine tag are not told apart when a workflow's runs are checked for having moved machines.
- Runs with no host record all carry the tag `unrecorded` and fall into one column.
- A message the engineer types inside a measured interval (while the model or a tool is running) is not marked as engineer wait: only a gap between intervals is.
- Model time is the time spent waiting on the model service, and also the waits on subagents and background tasks. GPU or accelerator time is not measured, on any machine.
- A run, on a machine, counts for the comparison only when each of the five steps (init, plan, implement, qc, close) has at least one clocked Log entry: `compare` skips a run with a step that has none, or that never ran, and says so on stderr. A cost-only line in a step that also has a clocked entry does not drop the run. `run` still totals the clocked entries of such a run and footnotes the rest.
- The snapshot ends right before the Log line, so what follows it belongs to no bucket: the commit, the push, the final report and any later step of the skill (init's `agy map` run is one). The five buckets sum to the snapshot's wall time, which is shorter than the step's.
- agy's seconds stay in the Tools bucket: the snapshot does not move them to Model, so the buckets and `compare` mean what they meant without agy. The duration beside an agy row is shown there and added to no bucket.
- There is no money for agy, in any line or table.
- Only a successful `review.sh run` is recorded. A run that failed, timed out or answered unusably adds no row and no tokens.
- An agy run counts for a skill's snapshot when it is in the same repository, has the same session and its time lies inside the window (`clock.sh snap` also ends it at the snapshot's end time). The review point is not the skill: the map runs under init, the spec tests under implement, the wiki pages are written by `/codeo:docs`, which is outside the workflow and takes no snapshot.
- The token formula is applied when a record is read, from the one check in `cache-result.txt` (agy 1.5.31, 2026-12-15): `input_tokens` 14842 and `cache_read_tokens` 18253 were separate, and `total_tokens` 19744 is the input and output only. The formula is verified for that agy version; a later agy that changes the meaning of its figures changes it.
- A figure is a measure of this session: the time before the skill's invocation and any other session on the workflow are not in it.

## Platforms

The Log time part has the same format on every platform, and the clock reads time with `jq` only, never with `date` arithmetic, so the same transcript gives the same figures on Linux, macOS and WSL.

| Platform | Machine tag | Notes |
|---|---|---|
| Linux | `linux-<arch>` | |
| macOS | `macos-<arch>` | The host record names it `macOS` or `Darwin` |
| WSL | `wsl1-<arch>` or `wsl2-<arch>` | Recognised by the WSL marker in the recorded OS |
| DGX Spark | `linux-<arch>` | Treated as Linux: its OS, DGX OS, is a Linux distribution, and the distribution is not part of the tag |

What the DGX Spark, like every platform, does not get: no accelerator or GPU time is measured, so its figures are times waiting on the model service, the tools and the network, which is what makes them comparable with those of a laptop; and the tag carries no hardware beyond OS family and architecture, so the machine's name and size appear only in the label of the workflow total and the comparison, taken from the host record. Nothing in the clock is specific to it.

## Environment variables

| Variable | Read by | What it does |
|---|---|---|
| `CODEO_CLOCK_NOW` | `clock.sh snap` | Ends the snapshot at this ISO-8601 time (`Z` or an offset, as for `--since`) instead of now. For tests: a fixed end gives a fixed figure |
| `CODEO_HOST_RECORD` | `lib/host.sh`, so the machine tag and label | The path of the host record, instead of `$HOME/.codeo-host`. The record is read as text, never sourced |
| `CLAUDE_CODE_SESSION_ID` | `clock.sh snap`, `usage.sh`, `review.sh run` | Names the session whose transcript is read, and the session each agy record stores; set by Claude Code, and under Claude Code `snap` stops without it |
| `CLAUDE_CONFIG_DIR` | `clock.sh snap` | Where the transcripts live, `$HOME/.claude` when unset |

## How a figure travels

```mermaid
flowchart LR
    T[Session transcript] --> S["clock.sh snap"]
    S --> L["clock.sh log"]
    S --> B["clock.sh table"]
    G[("clock.* in .codeo/config.json")] --> B
    L --> D["Dossier ## Log line"]
    B --> E["Compact table above the closing block, only when clock.chat is step"]
    D --> R["clock.sh run --comment"]
    G --> R
    R --> C["Workflow total comment on the issue, unless clock.comment is off"]
    C --> M["clock.sh compare"]
    H["Host record"] --> L
    H --> R
    A["review.sh run (agy)"] --> J["agy-runs.jsonl in the git common directory"]
    J --> S
    J --> U["usage.sh"]
    U --> D
```

The snapshot is taken once per invocation, so the Log line and the tables of one step carry the same figures. The agy path joins at two points: `review.sh run` appends one record per successful run, and both `clock.sh snap` (for the tables) and `usage.sh` (for the Log line) read the records of the session and window, so the tables and the Log line carry the same agy figures; the Log line then carries them to `run`. `run` reads only what the dossiers recorded, which is why a step whose Log line says `time: unavailable` has no clock. See [the benchmark issue](benchmark-issue.md), [the dossier](dossier.md) and [the hand-off protocol](handoff.md).
