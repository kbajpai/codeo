# agy plugins, hooks, skills and transcripts: findings (#362)

> **Status:** findings, written from the recorded results of `tests/fixtures/agy/spike-capture.sh`, run against agy 1.6.1 and claude 2.1.353 on 2026-12-19 (the date of each result file is in its `date:` line). Nothing is built: no adapter, plugin package or backend exists. Every claim is read from a result file under `tests/fixtures/agy/`, named with the tool version that produced it; a claim without a fixture is marked `not recorded`.

The question: which of the earlier assumptions about agy's plugins, hooks, skills and transcripts, and about `claude -p` as a second backend, hold? The capture runs one sub-command per item (`plugins`, `hooks`, `env`, `skills`, `transcripts`, `transcripts-interactive`, `claude`) from a throwaway directory with short invented prompts, and the global-state probes run under a temporary `HOME`. See [The spike capture](../../tests/fixtures/agy/README.md#the-spike-capture).

## Contents

- [Assumptions](#assumptions)
- [What could not be recorded and why](#what-could-not-be-recorded-and-why)
- [Recommendations](#recommendations)
- [Provenance](#provenance)

## Assumptions

One verdict each: `confirmed`, `different` (the "What the record shows" column says how), `not possible`, or `not recorded`. Fixtures are in `tests/fixtures/agy/`.

| Id | Earlier assumption | Verdict | What the record shows | Fixture | Version |
|---|---|---|---|---|---|
| A1 | a root `plugin.json` and a root `hooks.json` | confirmed | a plugin with a root `plugin.json`, a root `hooks.json` and `skills/` validates (exit 0, manifest `plugin.json`, one hook, one skill); installed from a directory, its `PreInvocation` hook fired in a `--print` call. For a workspace `hooks.json` both the wrapper form and the named form give 12 events (`spike-hooks-result.txt`) | `spike-plugins-result.txt`, `spike-hooks-result.txt` | agy 1.6.1 |
| A2 | both `.claude-plugin/plugin.json` and a root manifest coexist in one repository | confirmed | the dual layout validates under agy (exit 0, manifest `plugin.json`) and under `claude plugin validate` (exit 0, warnings only); agy reads the root `plugin.json`, claude the `.claude-plugin/` one. A Claude-only plugin fails `agy plugin validate` (exit 1: "`plugin install` converts it, but it doesn't load as is") and the install of one exits 0 | `spike-plugins-result.txt` | agy 1.6.1, claude 2.1.353 |
| A3 | `agy plugin install` can pin a git tag or SHA, and installs non-interactively | different | the `@tag` forms tried do not pin, and no pin syntax was found: `dir@ref` and `repo@tag` (no scheme) exit 1 "not a directory", `https URL@tag` exits 1 "clone failed, repo not found" while the same URL unpinned installs, and `plugin help install` prints general usage only. No `--ref`, `#tag`, `--tag` or post-install checkout was tried. The non-interactive half holds: an install with stdin from `/dev/null` exits 0 with no prompt | `spike-plugins-result.txt` | agy 1.6.1 |
| A4 | installed plugin metadata (path, repo, ref) is readable from a known place | different | `agy plugin list` gives `name`, `path`, `source`, `version`, `enabled`, `skills` (and `hooks` for a directory install); the installed manifest holds `components`, `importedAt`, `name`, `source`; there is no repo or ref key for a directory or a git install, and `config.json` is unchanged. The `source` value is shown only for the directory install and the manifest keys of the git install are not listed. The `installed-metadata` value is cut at 300 characters, so what it does not show (the files of a converted Claude-only plugin) is not cited | `spike-plugins-result.txt` | agy 1.6.1 |
| A5 | camelCase hook payloads | confirmed | the stdin of the five events with a recorded key list (`PreToolUse`, `PostToolUse`, `Stop`, `SessionStart`, `PreInvocation`) has camelCase top-level keys (`hookEventName`, `conversationId`, `toolCall`, `transcriptPath`, `workspacePaths`, ...) | `spike-hooks-result.txt`, `spike-hooks-stdin-pretooluse.json` | agy 1.6.1 |
| A6 | `PreInvocation` with `invocationNum` exists | confirmed | `PreInvocation` is offered and fired (3 times in one read run); its stdin has `invocationNum` and `initialNumSteps` | `spike-hooks-stdin-preinvocation.json` | agy 1.6.1 |
| A7 | `PostToolUse`, `Stop` and `SessionStart` exist | confirmed | all three are offered and fired in one run, each with a stdin sample (`Stop` carries `terminationReason`, `fullyIdle`, `executionNum`) | `spike-hooks-result.txt`, `spike-hooks-stdin-stop.json` | agy 1.6.1 |
| A8 | hook output is strict `{"decision","reason"}` | different | `deny` blocks the call (the file was not created, the reason reached agy's answer) and `allow` lets it through, but `block` does not block (the file was created). A hook that exits 1 with no output, or prints non-JSON, lets the call through (fails open, as in 1.5.28). Whether other keys are rejected (the "strict" part) is not recorded | `spike-hooks-result.txt` | agy 1.6.1 |
| A9 | tool names `edit_file` and `invoke_subagent` exist (with `read_file`, `run_command`, `write_file`) | confirmed | the model called `edit_file`, `invoke_subagent`, `read_file`, `run_command` and `write_file`; `send_message` also appeared | `spike-hooks-result.txt` | agy 1.6.1 |
| A10 | a `PLUGIN_ROOT` variable is set in hooks | confirmed | agy adds `PLUGIN_ROOT` (equal to the plugin's install directory), `PLUGIN_DATA` and `ANTIGRAVITY_CONVERSATION_ID` to a hook's environment | `spike-env-result.txt` | agy 1.6.1 |
| A11 | the same variable reaches a `run_command` executed from a `SKILL.md` | different | `PLUGIN_ROOT` is absent from the skill's shell; the shell gets eleven `ANTIGRAVITY_*` names instead (`ANTIGRAVITY_AGENT`, `..._CONVERSATION_ID`, `..._PROJECT_ID`, ...) | `spike-env-result.txt` | agy 1.6.1 |
| A12 | Claude `SKILL.md` frontmatter (`model:`, `argument-hint:`) is ignored, not rejected | confirmed | confirmed for "not rejected" only: `agy plugin validate` exits 0 with 0 findings naming either field and the skill loaded and ran. "Ignored" is not recorded: the `--print` stream-json init event has no model field, and the hook `modelName` or transcript `model` was not used to check the effect of a skill `model: opus` | `spike-skills-result.txt` | agy 1.6.1 |
| A13 | `superpowers` installs and loads under `agy`; namespaced skills (`/codeo:qc`) are invocable and chainable | confirmed | the public `superpowers` installs from an unpinned https URL (exit 0, no prompt, 15 skills) and `/superpowers:using-superpowers` ran; `/spike-probe:probe` expanded and ran its script; a skill that only says "follow the skill named probe" ran both scripts in order. agy has no skill tool in its init list. Caveats: codeo itself was never installed, so `/codeo:qc` itself is not recorded; a plain `/probe` expanded nothing yet its script ran, and `/nonesuch:probe` did nothing | `spike-skills-result.txt` | agy 1.6.1 |
| A14 | subagent models are `flash_lite`, `flash`, `pro`, `inherit` | confirmed | `agy plugin validate` accepts an agent `model:` of `inherit`, `flash_lite`, `flash`, `pro` and rejects nine ids (`opus`, `sonnet`, `haiku`, `default` and five others, among them `gemini-4-neon-high`); `agy models` lists 23 ids in 8 families. Which model ran is not observed in the `--print` stream; hook `modelName` and transcript `model` exist but were not used to check `inherit` or an agent `model:` | `spike-skills-result.txt`, `spike-hooks-result.txt`, `spike-transcripts-result.txt` | agy 1.6.1 |
| A15 | a hook payload's `transcriptPath` exists, in a known format, with timestamps, tokens, subagent calls | confirmed | 8 of 8 logged payloads carry `transcriptPath`, pointing at `brain/<id>/.system_generated/logs/transcript_full.jsonl`, which exists after the run; it is JSONL with `created_at` (ISO-8601 UTC) on every line, `input_tokens`, `output_tokens` and `cache_read_tokens` on model-response lines, and `tool_calls[].name` showing the `invoke_subagent` call. A subagent has its own transcript file whose keys differ from the parent's | `spike-transcripts-result.txt`, `spike-transcripts-shape.txt` | agy 1.6.1 |
| A16 | `claude -p` can be a read-only second backend with the `--json-schema` shape and usage fields `review.sh` needs | different | the shape and usage hold: a `--json-schema` call returned a valid `structured_output`, and `usage` and the top-level result carry `input_tokens`, `cache_creation_input_tokens`, `cache_read_input_tokens`, `output_tokens`, `total_cost_usd` and `modelUsage`. Read-only is not settled: `--tools ""` (one run) had init tools [none], no `tool_use` events and did not write `ro1.txt`; `--permission-mode plan` (one run) made a `Write` `tool_use` aimed at a plan file and `ro2.txt` was not created; `--setting-sources user` suppressed project hooks and skills (hook marker no, project skill no). The `--bare` restriction is not recorded (it needs an API key: "Not logged in") | `spike-claude-result.txt`, `spike-claude-sample.json` | claude 2.1.353 |

## What could not be recorded and why

- **`--bare` restriction (A16).** Not recorded: the run exited 1 with "Not logged in · Please run /login", because `--bare` needs an API key. The `untrusted-input-hooks` line in `spike-claude-result.txt` holds `bare: [not recorded: ...]` inside a `recorded —` line; it is not a negative.
- **`--tools ""` (A16).** One run: init tools [none], no `tool_use` events, `ro1.txt` not written. One run is not a stable fact.
- **Plan mode (A16).** One run only: a `Write` `tool_use` aimed at a plan file; `ro2.txt` was not created in the work directory.
- **Hook output keys (A8).** Whether keys other than `decision` and `reason` are rejected is not recorded.
- **Plugin metadata (A4).** The `installed-metadata` value of `spike-plugins-result.txt` is cut at 300 characters and lost the list of files a converted Claude-only plugin gets; the findings do not cite it. Re-run `plugins` with a split key to record it. The uninstall exit of the unpinned-URL control install is not checked.
- **Which model ran (A12, A14).** Not observed in the `--print` stream-json init event, which has no model field. The hook payloads carry `modelName` and the transcript lines carry `model`, but neither was used to check what `inherit`, an agent `model:` or a skill `model: opus` selects; that is not recorded.
- **Engineer wait in a transcript (A15).** In the `--print` read run under `accept-edits` the JSONL has no wait; the SQLite `steps.permissions` column is wait-like, but its contents were not read, so this is not a flat "none". In the interactive run the recorded line says there is none in the JSONL keys `type`, `status`, `source`, with 2 user inputs, 2 model responses and a gap of 137 s between the first reply and the second user input, no tool-call lines and no `--mode` flag; the approval wait is not covered, because the prompts were tool-free.
- **Antigravity App.** `not-recorded`: no App in the issue container.
- **Failure messages.** The `failure-codes` messages of `spike-claude-result.txt` are cut with "..." for length.
- **Capture limits.** The `all` run summary does not show how many items were `not-recorded`; under `all`, `set -e` is off inside items, so a setup command can continue after a failure; the hook events line of `spike-hooks-result.txt` is cut at 300 characters; the capture removes agy state by listing, so it runs with no other agy session active.

## Recommendations

One line per on-hold item: `file as written`, `rewrite` (and what changes) or `drop`.

- **symmetric review engine:** rewrite — the `claude -p` side has the `--json-schema` shape and the usage fields (A16), but read-only is not settled: `--tools ""` and plan mode are one run each (plan mode aims a `Write` at a plan file), `--setting-sources user` suppressed project hooks and skills, and `--bare` is not recorded. The rewritten issue puts the read-only mechanism first.
- **native plugin and hook adapter:** rewrite — the layout holds (A1, A2), hooks have `PLUGIN_ROOT` and camelCase payloads (A5, A10), `deny` blocks (A8). Change: the `@tag` forms tried do not pin and no pin syntax was found (A3), no repo or ref is recorded (A4), only `deny` blocks and a failing hook fails open (A8).
- **host-neutral skills:** rewrite — namespaced invocation and text-driven chaining work and `model:`/`argument-hint:` are not rejected (A12, A13). Change: a skill's `run_command` has no `PLUGIN_ROOT` (A11), there is no skill tool, and the effect of the Claude frontmatter is not recorded.
- **agy transcripts:** file as written — `transcriptPath`, JSONL with timestamps, token fields and subagent calls are recorded (A15); the approval wait and the Antigravity App stay unrecorded (see above).
- **multi-model docs:** rewrite — document what the fixtures record: the accepted agent model ids `flash_lite`, `flash`, `pro` and `inherit` and the rejected ones (for example `gemini-4-neon-high`), and the 23 ids in 8 families of `agy models` (A14). Say that observing which model ran, through hook `modelName` or transcript `model`, is not recorded.

## Provenance

| What | Source |
|---|---|
| Plugins | `spike-plugins-result.txt`, 2026-12-19, agy 1.6.1, claude 2.1.353 |
| Hooks | `spike-hooks-result.txt` and `spike-hooks-stdin-*.json`, 2026-12-19, agy 1.6.1 |
| Environment | `spike-env-result.txt`, 2026-12-19, agy 1.6.1 |
| Skills | `spike-skills-result.txt`, 2026-12-19, agy 1.6.1 |
| Transcripts | `spike-transcripts-result.txt` and `spike-transcripts-shape.txt`, 2026-12-19, agy 1.6.1 (the interactive line was captured by the engineer in a terminal) |
| claude backend | `spike-claude-result.txt` and `spike-claude-sample.json`, 2026-12-19, claude 2.1.353 |
| Boundary re-check of fail-open hooks | `spike-hooks-result.txt` (`failing-hook`, `invalid-hook`) against `boundary-hook-result.txt` (agy 1.5.28), see [the read-only boundary findings](2026-12-09-agy-read-only-boundary-325-findings.md) |
