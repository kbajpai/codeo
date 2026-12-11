# Clock codeo runs in time buckets (#244) — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Every `init`, `plan`, `implement`, `qc` and `close` ends with a time table and a token table above its closing block; each step's `## Log` line carries the same five-bucket breakdown; a workflow's end posts one total table on the issue; `scripts/clock.sh` prints one run's totals and a per-machine comparison; and a fixed benchmark issue can be filed per run.

**Architecture:** One new script, `scripts/clock.sh`, with five verbs. `snap <skill>` makes one pass over the session transcript (and its subagent transcripts) and prints a JSON snapshot: the wall time split into five buckets, plus tokens per model. `log <snap>` and `table <snap>` render that one snapshot as the Log part and as the two Markdown tables, so the Log line and the table can never disagree. `run <N>` sums the Log parts of an issue's dossiers into a per-step total. `compare` reads the total comments of benchmark issues into one column per machine. `bench` files a fresh benchmark issue. `usage.sh` is not touched, so the `cost: codeo <version>` parsers keep working. Skills call `clock.sh` before their closing block, and `close` posts the total through a new `github.sh issue comment` verb.

**Tech Stack:** bash, `jq`, `gh api` through `scripts/github.sh`; tests are `tests/*.test.sh` run by `bash tests/run.sh`.

**Spec:** none; the issue (`.codeo/244/issue.md`) and the answers to Q1-Q5 in `.codeo/244/plan.md` are the design.

## Global Constraints

- **Buckets.** `model`, `tools`, `network`, `engineer`, `idle`. They partition the wall time exactly: every instant from the skill's invocation to the snapshot belongs to one bucket, so the five sum to `wall`.
- **Classification (Q1, A).** A Bash call is `network` when its whole command is `gh`, `scripts/github.sh`, `curl`, `wget`, or `git` with `push`, `fetch`, `pull`, `clone` or `ls-remote`; any other tool call is `tools`. A mixed call (a script that builds then pushes) is `tools`.
- **Waiting (Q2, A).** A gap ending at a message the engineer typed, after the assistant stopped on a question, gate or dossier stop, is `engineer`; so is a tool call held at a permission prompt the engineer answered. Any other gap over 60 seconds with nothing pending is `idle`. Time spent waiting on a subagent or a background task is `model`. A gap of 60 seconds or less joins the interval before it.
- **Unmeasured.** A bucket the transcript cannot measure (no request timestamps, a resumed session with no invocation marker and no `--since`) prints `unmeasured`, never `0` and never an estimate. Its time is shown as an `unmeasured` remainder so the row sum still equals the wall time.
- **Same format everywhere.** Time is read with `jq` only (`fromdateiso8601`), never `date -d` or `date -j`, so Linux, macOS and WSL print identical output. The DGX Spark is treated as Linux; the docs list what it cannot do.
- **Log line.** `usage.sh`'s output (`codeo <version> · <N>m · <model groups>`) is unchanged and stays first, so `lib/version.sh`'s `cost: codeo <version>` parse and `dossier-check.sh`'s ` · cost: ` check hold. The clock part is appended after it: ` · time: model 4m12s · tools 1m05s · network 0m38s · engineer 6m40s · idle 0m00s · wall 12m35s · on <tag>`. `<tag>` is the machine tag (Q4, A): short, from `~/.codeo-host` (`host_os`, `host_arch`), `unrecorded` when there is no record.
- **Machine label (Q4, A).** From `~/.codeo-host` (`host_name`, `host_os`, `host_arch`, `host_cpus`, `host_memory`, `engine`), never from `lib/machine.sh`. The posted workflow total carries the full label and the same figures as a hidden `<!-- codeo-clock {...} -->` record, which `compare` reads. Engineer wait and idle are shown in `compare` but kept out of its machine figure.
- **Tables.** Plain Markdown only: icons, bold totals, block-character bars. Cells go through `lib/mdcell.sh`. No money anywhere. Tokens show input, cached, output and total, per model, with subagents on their own rows and an all-models row.
- **Pace.** One `jq` pass per snapshot over the transcript files, as `usage.sh` does. No per-event process spawns.
- **Closing block.** The tables go above the rule, which `docs/handoff.md → Closing block` already allows. The standalone skills (`issue`, `triage`, `doctor`, `meta`, `setup`, `cleanup`, `wiki`) are untouched.
- **Order of tasks.** The suite proves everything; no task runs against a shared environment (none is configured), so no task carries `Needs lease:`, and none runs on the engineer's own host (the lock's `host` is `container`), so none carries `Runs on:`. Running the benchmark on the four machines is out of scope.
- **Proof form.** The suite is `shell` (`bash tests/run.sh`). Its runner takes a substring pattern and runs only the matching test files, so a task's proof is `bash tests/run.sh <pattern>` and must print that file's `all cases passed` and exit 0. The last task runs the whole suite.
- **Invariants:** none configured (`.invariants` unset), so no invariant check applies.
- **Documentation:** Tasks 9 and 10 move `docs/handoff.md` (the "log carries the cost" paragraph and the Closing block section), `docs/dossier.md` (the Log line rule and example), `docs/skills.md` (the five skills' sections), a new `docs/clock.md`, `README.md` (one link), and a `changelog.d/244.md` fragment. No wiki module is configured, so no wiki page moves.
- **Rule inventory.** Task 9 adds `close` rules; `docs/skills-inventory.md` and its pinned hash are updated in the same task with `bash tests/inventory.test.sh --update`.
- **Footprint `exclusive:`** is `skill:init`, `skill:plan`, `skill:implement`, `skill:qc`, `skill:close`. No other workflow is in flight (`inflight.sh` reported none), so no overlap is raised.

## Where each figure comes from

```mermaid
flowchart LR
  T[session transcript + subagents/*.jsonl] --> S[clock.sh snap]
  S --> J[(snapshot JSON, mktemp)]
  J --> L[clock.sh log] --> LL[Log line: time part]
  J --> B[clock.sh table] --> TT[time + token tables, above the closing block]
  LL --> D[(dossier ## Log)]
  D --> R[clock.sh run N] --> W[workflow total table]
  W --> C[close: github.sh issue comment]
  C --> G[(issue comment + hidden record)]
  G --> M[clock.sh compare] --> X[one column per machine]
  H[~/.codeo-host] --> L
  H --> W
```

## Review Focus

- The partition rules in Task 2 are the heart of it: every second must land in exactly one bucket. Its fixtures cover each rule once.
- `usage.sh` stays byte-for-byte as it is; Task 4 proves the Log line still parses.
- Task 9 changes `close` in three places (merged close, abandon, stash). Each must post the total once and never block the close if the post fails.

---

### Task 1: Fixtures and the failing test file

**Files:** Create `tests/clock.test.sh`, `tests/fixtures/clock/` (transcripts: `plain.jsonl`, `network.jsonl`, `waits.jsonl`, `subagent.jsonl`, `no-requests.jsonl`).

- [ ] **Step 1: Write the fixtures** as hand-made transcripts in the shape the real ones have (checked against this session's): `user` entries with `<command-name>/codeo:<skill></command-name>` and `message.content`; `assistant` entries with `timestamp`, `message.{id,model,usage}` and `tool_use` content; `user` `tool_result` entries carrying `toolUseResult` and `permissionDecision`; `api-request` entries with `timestamp`. Each fixture's expected bucket seconds are written beside it in `tests/fixtures/clock/expected.tsv` (`fixture<TAB>model<TAB>tools<TAB>network<TAB>engineer<TAB>idle<TAB>wall`), so a case reads its answer from data.
- [ ] **Step 2: Write `tests/clock.test.sh`** in the header-comment, `assert_eq` and `case_desc` style of `tests/usage.test.sh`, with one case per fixture calling `scripts/clock.sh snap qc` (via `CLAUDE_CONFIG_DIR`, `CLAUDE_CODE_SESSION_ID` as in `usage.test.sh`) and comparing each bucket to `expected.tsv`; plus a case that the five buckets sum to `wall`.
- [ ] **Step 3: Run it to see it fail.**

**Proof of done:** `bash tests/run.sh clock` → fails with `scripts/clock.sh: No such file` (the script does not exist yet). That failure is the expected state at the end of this task.

### Task 2: `clock.sh snap` — the five buckets

**Files:** Create `scripts/clock.sh` (header comment with usage, `set -euo pipefail`, `die`, `snap` verb); `lib/clock.jq` (the partition filter, so `jq` is one pass and the rules read as data).

- [ ] **Step 1:** Find the transcript and subagent files exactly as `usage.sh` does (`CLAUDE_CONFIG_DIR`, `CLAUDE_CODE_SESSION_ID`, `<sid>/subagents/*.jsonl`), and the start as the latest invocation of `/codeo:<skill>`; `--since <ISO>` overrides.
- [ ] **Step 2:** In `lib/clock.jq`, build intervals from the main transcript: model = request start (`api-request` timestamp) to the last `assistant` entry of that request; tool = `tool_use` to its `tool_result`, classified by Q1's rule, or `engineer` when `permissionDecision.source` is `user`; gaps classified by Q2's rule (ends at a typed message after an assistant stop → `engineer`; ends at a task notification → `model`; over 60 s otherwise → `idle`; 60 s or less → joins the previous interval). Subagent files add no wall time of their own.
- [ ] **Step 3:** Print JSON: `{skill, start, end, wall, buckets:{model,tools,network,engineer,idle}, unmeasured:[…], models:[…]}` with seconds as integers, and `null` for an unmeasured bucket.
- [ ] **Step 4:** Make the Task 1 cases pass; add a case where `no-requests.jsonl` reports `model` as `null` with the remainder in `unmeasured`.

**Proof of done:** `bash tests/run.sh clock` → prints `all cases passed`, exit 0.

### Task 3: Tokens in the snapshot

**Files:** Modify `scripts/clock.sh`, `lib/clock.jq`, `tests/clock.test.sh`.

- [ ] **Step 1: Failing case first.** Add a case with one main-thread model and one subagent model; it expects per-model `input` (fresh plus cache-creation), `cached`, `output`, `total`, subagent rows marked `(subagents)`, and an all-models row. Run it and see it fail on a missing `tokens` key.
- [ ] **Step 2:** Add `tokens` to the snapshot, using `usage.sh`'s own counting (unique by `message.id`, synthetic skipped) so the two scripts agree on every number.
- [ ] **Step 3:** Add a case that `snap` output contains no `$`, `cost` or `usd` field (no money).

**Proof of done:** `bash tests/run.sh clock` → `all cases passed`, exit 0.

### Task 4: `clock.sh log` and `clock.sh table`

**Files:** Modify `scripts/clock.sh`; source `lib/mdcell.sh`, `lib/version.sh`; create `lib/host.sh` (reads `~/.codeo-host` keys without sourcing it; `CODEO_HOST_RECORD` override as `meta.sh` does); modify `tests/clock.test.sh`.

- [ ] **Step 1: Failing cases first:** `log` prints the exact ` · time: model 4m12s · tools 1m05s · network 0m38s · engineer 6m40s · idle 0m00s · wall 12m35s · on linux-x86_64` for a known snapshot, with `unmeasured` in place of a null bucket; `table` prints the two tables from the issue's example (header row, `--:` alignment, bold totals, bars of 10 block characters, shares that round to 100%, a wall row); a line built by appending `log` to a `usage.sh`-style prefix still matches the `cost: codeo <version>` regex from `lib/version.sh:75` and passes `dossier-check.sh`'s Log checks; every table row has the same cell count (renders on GitHub).
- [ ] **Step 2:** Implement `log` and `table`; machine tag from `lib/host.sh`, `unrecorded` without a record.
- [ ] **Step 3:** Run the cases on a macOS-style record and a WSL-style record in the fixture (`host_os` with `(WSL2, …)`) and check the output format is identical apart from the tag.

**Proof of done:** `bash tests/run.sh clock` → `all cases passed`, exit 0; and `bash tests/run.sh dossier-check` → exit 0 (the fixture Log line passes).

### Task 5: `clock.sh run <N>` — one run's totals

**Files:** Modify `scripts/clock.sh`, `tests/clock.test.sh`; fixtures `tests/fixtures/clock/dossiers/` (an `init.md`…`close.md` set, one with two rounds, one old line with no time part).

- [ ] **Step 1: Failing cases first:** the per-step table (init, plan, implement, qc, close; send-back rounds summed into their step) with the Total row and a tokens column from the Log line's model groups; a line with no ` · time: ` part reads `no clock` for that step and is left out of the sums (never counted as zero); an issue under `.codeo/done/<N>/` reads the same as a live one; `--json` prints the machine record used by the comment.
- [ ] **Step 2:** Implement `run`: read every `.codeo/<N>/*.md` (or `.codeo/done/<N>/`) `## Log` entry, parse with `jq`-free bash `read` and the fixed labels, sum per step.

**Proof of done:** `bash tests/run.sh clock` → `all cases passed`, exit 0.

### Task 6: `github.sh` issue verbs

**Files:** Modify `scripts/github.sh` (verbs and header text); modify `tests/github.test.sh` (its `gh api` stub fixtures).

- [ ] **Step 1: Failing cases first**, in the existing stub style: `issue comment <N> <body-file>` POSTs to `repos/<repo>/issues/<N>/comments`; `issue comments <N>` lists comment bodies; `issue create <title> <body-file> [label…]` POSTs and prints `{number,html_url}`; `issue list-label <label>` lists `{number,state}` of issues carrying it. A failed call leaves stdout empty with one reason on stderr, like the others.
- [ ] **Step 2:** Implement the four verbs as plain REST through `gh api`.

**Proof of done:** `bash tests/run.sh github` → `all cases passed`, exit 0.

### Task 7: `clock.sh compare`

**Files:** Modify `scripts/clock.sh`, `tests/clock.test.sh`; fixtures for two machines' total comments.

- [ ] **Step 1: Failing cases first:** given two total comments with different machine labels, `compare` prints a table with one column per machine, a row per bucket (`model`, `tools`, `network`), engineer wait and idle in a separate "not compared" block, and a header row naming each machine from its record; two runs on the same label are averaged and say so; a comment without the hidden record is skipped with one line; a bucket `unmeasured` on one machine prints `unmeasured` in its cell. A `--file <comment>…` form reads local bodies so the test needs no network.
- [ ] **Step 2:** Implement `compare`: list the `benchmark`-labelled issues (`github.sh issue list-label`), read each issue's total comment (`issue comments`), parse the hidden record.

**Proof of done:** `bash tests/run.sh clock` → `all cases passed`, exit 0.

### Task 8: The benchmark issue and `clock.sh bench`

**Files:** Create `docs/benchmark-issue.md` (title, body, acceptance criteria and the run recipe); modify `scripts/clock.sh`, `tests/clock.test.sh`.

- [ ] **Step 1: Write `docs/benchmark-issue.md`:** a task that depends on no repository state — add one small shell script `bench/hello.sh` that prints a fixed line, with a test `bench/hello.test.sh` — so each machine does identical work; the acceptance criteria are exactly those two files passing; the recipe is init, plan, implement, qc, then `/codeo:close` and abandon, and says nothing merges. The text names no project (agnostic lint).
- [ ] **Step 2: Failing cases first:** `bench` reads the title and body from that doc, files a fresh issue through `github.sh issue create` with the `benchmark` label (creating the label through `github.sh label create` when `label list` lacks it), and prints the issue number; run twice it files two issues; with the doc missing it fails with one line.
- [ ] **Step 3:** Implement `bench`.

**Proof of done:** `bash tests/run.sh clock` → `all cases passed`, exit 0; and `bash tests/run.sh links` → exit 0 (the new doc's links resolve).

### Task 9: Wire the five skills and the total comment

**Files:** Modify `skills/init/SKILL.md`, `skills/plan/SKILL.md`, `skills/implement/SKILL.md`, `skills/qc/SKILL.md`, `skills/close/SKILL.md`; `docs/skills-inventory.md` and `tests/fixtures/skills-inventory.rules.sha256`; `tests/qc-skill.test.sh`, `tests/close-skill.test.sh`, `tests/init-skill.test.sh`, `tests/plan-skill.test.sh`, `tests/implement-skill.test.sh`.

- [ ] **Step 1: Failing cases first**, per skill test: the skill text runs `clock.sh snap <skill>` into a `mktemp` file once, appends `clock.sh log` after `usage.sh`'s output on its Log line, prints `clock.sh table` above its closing block, and names `clock.sh` only as `bash "${CLAUDE_PLUGIN_ROOT}/scripts/clock.sh"` (the skills lint requires it). For `close`: the merged close (after step 15), the stash and the abandon each run `clock.sh run <N>` and post it with `github.sh issue comment`, once, with the hidden record; a failed post is reported with the body and does not stop the close; a re-run posts a new comment that records only what is new.
- [ ] **Step 2:** Edit the five skills at the places the exploration found: init (`:344` and the closing exits), plan (`:408`, step 11), implement (`:423`, `:429`), qc (`:552`, `:590`), close (`:242`, `:328`, `:487`, `:608`, `:780` and the stash, abandon and merged exits). The skill that fails to run `clock.sh` prints `clock: unavailable — <reason>` in place of the tables and writes `time: unavailable` in the Log, never an estimate.
- [ ] **Step 3:** Add `close` rule markers for the posted total, then `bash tests/inventory.test.sh --update`.

**Proof of done:** `bash tests/run.sh skill` → `all cases passed` for every `*-skill.test.sh` and exit 0; `bash tests/run.sh inventory` → exit 0; `bash tests/run.sh closing` → exit 0.

### Task 10: Documentation

**Files:** Create `docs/clock.md`, `changelog.d/244.md`; modify `docs/handoff.md`, `docs/dossier.md`, `docs/skills.md`, `README.md`, `docs/benchmark-issue.md` (link only); `tests/env-allow.tsv` only if a `CODEO_*` variable is read (none planned).

- [ ] **`docs/clock.md`** — what each bucket means and how a call is sorted (Q1, Q2), the Log time part, the two step tables, the workflow total, `clock.sh run`, `compare`, `bench`, the benchmark's recipe, what `unmeasured` means, and a short Linux / macOS / WSL / DGX Spark section listing what the Spark cannot do. A Mermaid flowchart (the one above) shows how a figure reaches the comment.
- [ ] **`docs/handoff.md`** — "The log carries the cost" paragraph gains the time part and its `unavailable` form; the Closing block section gains one sentence that the clock tables sit above the rule for the five skills.
- [ ] **`docs/dossier.md`** — the Log line rule and example (`:221`, `:235-238`) show the appended time part, and say `codeo <version>` stays first.
- [ ] **`docs/skills.md`** — the five sections' "Writes" bullets; **`README.md`** — one link to `docs/clock.md`.
- [ ] **`changelog.d/244.md`** — `Safe to bump mid-workflow: yes`, then bullets ending `(#244)`.

**Proof of done:** `bash tests/run.sh links` → exit 0; `bash tests/run.sh skills-doc` → exit 0; `bash tests/run.sh changelog` → exit 0; `bash tests/run.sh env-docs` → exit 0.

### Task 11: The whole suite and lint

**Files:** none (fixes to files above only).

- [ ] **Step 1:** Run `shellcheck scripts/clock.sh lib/host.sh` (the project's `tools` list names it) and fix findings.
- [ ] **Step 2:** Run the whole suite.
- [ ] **Step 3:** Run `bash scripts/dossier-check.sh .codeo/244` and confirm `plan.md` is clean (its `issue.md` drift predates this work and is not touched here).

**Proof of done:** `shellcheck scripts/clock.sh lib/host.sh` → no output, exit 0; `bash tests/run.sh` → every test prints `all cases passed`, exit 0.

---

## Options considered

| Question | Chosen | Rejected, and why |
|---|---|---|
| Network vs tools (Q1) | By command text | Only `gh` and `github.sh` (`git push` is slow for network reasons); instrumenting every script (touches every caller) |
| Engineer wait vs idle (Q2) | Gap ends at a typed message → engineer; other gaps over 60 s → idle; subagent waits → model | All gaps engineer, idle only inside a turn (idle would be nearly empty); merge the two (drops a bucket the issue lists) |
| Where it lives (Q3) | New `scripts/clock.sh` | A `codeo` host subcommand (man page, completion, help, manifest and about six tests, and no access to the transcript); folding into `usage.sh` (four skills and three tests depend on it) |
| Machine comparison (Q4) | Tag in the Log, full label in the posted comment | Label only in the comment (a run moved between machines is ambiguous in the dossier); local dossiers only (manual copying) |
| Benchmark (Q5) | Committed text, fresh issue per run | One reused issue (mixed history); text only, filed by hand (wording drifts) |
