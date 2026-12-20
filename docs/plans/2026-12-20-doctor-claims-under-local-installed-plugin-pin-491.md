# Doctor: judge `ruleset-claims` under local mode, and read the installed plugin for `plugin-pin` Implementation Plan (#491)

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** `/codeo:doctor` judges `ruleset-claims` under a committed `gate.mode: local`, where a ruleset that blocks `codeo-claim/**` or `codeo-live/**` goes unnoticed today, and a direct `bash scripts/doctor.sh` run judges the *installed* codeo plugin against `plugin.ref`, as `/codeo:doctor` already does.

**Architecture:** both changes stay in `scripts/doctor.sh`; `tools/rulesets.sh` is untouched, because it is this repository's own tool and ships with no plugin. (1) The rulesets-list read and the claims judgement move out of the `github` branch into two functions. The `local` branch calls them after printing the other six rows as `not checked`, and the fetch guard starts the rulesets-list read (not the base branch's effective rules) under `local`. A read that fails is a `fail` row, except GitHub's plan-unavailable 403, which is `ok`. (2) A new `codeo_installed_version` in `lib/version.sh` reads the installed-plugins file the `superpowers` row already reads; `plugin-pin` judges that version, with the same wording as today, and falls back to the running tree's version when the file has no `codeo` entry.

**Tech Stack:** bash 4.3+, `jq`, the project's `tests/*.test.sh` harness (`bash tests/run.sh <pattern>`), the stubbed `gh` in `tests/fixtures/doctor-lib.sh`.

**Spec:** the decisions in `.codeo/491/plan.md` (Q1-Q3, answered by the engineer, and the two settled calls under its Notes); no separate reference doc.

## Global Constraints

No invariants document is configured for this project, so there is no invariant check; the constraints below are the project's own.

- **Local-mode rule (issue criteria 1-3).** Under a committed `gate.mode` of `local`, `ruleset`, `ruleset-base`, `ruleset-review`, `ruleset-bypass`, `ruleset-branches` and `ruleset-tags` stay `ok … not checked, gate.mode is local` (their exact text and order are unchanged), and `ruleset-claims` is judged: `fail` when an active branch ruleset covers `codeo-claim/**` or `codeo-live/**` with a blocking rule, otherwise `ok` with `no active branch ruleset blocks codeo-claim/** or codeo-live/**`. The base branch's effective rules (`rules/branches/<base>`) are still not read under `local`. The committed mode alone decides, as #495 settled; a person's own setting never does.
- **Unreadable answers (Q1).** Under `local`, `ruleset-claims` fails closed: `gh` missing is `fail ruleset-claims: gh is not installed`; a list or a ruleset that cannot be read is `fail ruleset-claims: could not read …` (the `github` path's text). The one exception is a list read whose output holds both `HTTP 403` and `Upgrade to GitHub Pro or make this repository public to enable this feature`: that repository cannot have rulesets, so the row is `ok ruleset-claims: rulesets are not available for <owner>/<name>, so none blocks codeo-claim/** or codeo-live/**`. Any other 403 (permissions, rate limit) fails. The exception is not applied under `github`, whose rows are unchanged.
- **`plugin-pin` (Q2).** The row's version is the installed `codeo` plugin's when the installed-plugins file (`CODEO_PLUGINS_FILE`, else `$CLAUDE_CONFIG_DIR/plugins/installed_plugins.json`, else `~/.claude/plugins/installed_plugins.json`) has one for this project or for the user; otherwise it is the running tree's, as today. Every line the row prints keeps the text it has now. The "is it a release version" test moves to the chosen version, not the tree's.
- **Test isolation.** The doctor tests isolate `HOME` but not `CLAUDE_CONFIG_DIR`, so Task 4 makes the fixture unset it; without that, the host's installed plugin changes the `plugin-pin` cases.
- **Documentation moved by this change.** `docs/gate.md`, `docs/configuration.md`, `docs/troubleshooting.md`, `docs/skills.md`, `docs/setting-up.md`, `docs/release-checklist.md`, `CONTRIBUTING.md`, the header comments of `scripts/doctor.sh`, and `changelog.d/491.md`. Tasks 5-7 own them. `README.md` line 27 (that `/codeo:doctor` checks `ruleset-claims`) stays true and is not edited. The `wiki` module is not enabled. Historical records under `docs/plans/`, `.codeo/done/` and earlier `changelog.d/` fragments are not edited. Not this plan's: the wording leftovers of #490 and the `plugin-pin` note of #475 (the issue's out-of-scope line); a sentence either owns is left as it stands.
- **Overlap.** `inflight.sh` lists #412 and #441, both at `init`, with no footprint and no changed files, so there is nothing to compare; `overlap.sh` runs again on the written footprint at the hand-off. No resource in the config's `resources[]` is touched (`skills/**` and `tests/*-skill.test.sh` are not edited).
- **Order.** Every task is proved by the `shell` suite in this issue's own checkout. There is no shared environment, so no task carries `Needs lease:`, and the lock's host is `container`, so no task runs on the engineer's own host.

## Review Focus

Inputs the issue implies that no acceptance criterion names, most likely to bite first, each pinned by a test in the owning task:

1. A private repository on GitHub Free with `gate.mode: local` (the very projects the local gate is for): its rulesets list is refused with the plan-unavailable 403, so a naive "fail on any unreadable read" would fail `doctor` for all of them. Pinned by `doctor_gate_local_claims_is_ok_when_rulesets_are_unavailable_on_the_plan` (Task 2), with a generic 403 and a rate limit pinned as failures, and the same message under `github` pinned as still failing.
2. `plugin-pin` must not start failing in CI or on a gatekeeper that has no installed plugin: no file, an unreadable file and a file without a `codeo` entry all keep today's tree-based answer (Task 4).
3. An installed-plugins file lists the same plugin once per scope and once per project. The project's own entry wins over the user's; another project's entry is never used (Task 3).
4. The tests must not depend on the machine that runs them: the fixture drops `CLAUDE_CONFIG_DIR` (Task 4), and other test files that run `doctor.sh` are checked with a hostile installed-plugins file (Task 4, last step).

```mermaid
flowchart TD
    A[ruleset rows] --> B{committed gate.mode}
    B -- "not local" --> G[all seven rows read and judged, as today]
    B -- local --> C[six rows: ok, not checked, gate.mode is local]
    C --> D{gh installed?}
    D -- no --> F1[fail ruleset-claims: gh is not installed]
    D -- yes --> E[read the rulesets list, then each ruleset]
    E -- readable --> J[judge: blocks codeo-claim/** or codeo-live/** ?]
    E -- "403 plan-unavailable" --> O[ok: rulesets are not available for the repo]
    E -- "any other failure" --> F2[fail ruleset-claims: could not read ...]
```

```mermaid
flowchart TD
    P[plugin-pin] --> R{plugin.ref}
    R -- "absent / not vX.Y.Z" --> X["not pinned / cannot verify, as today"]
    R -- vX.Y.Z --> I{"installed-plugins file has a codeo entry<br/>for this project, else a user one?"}
    I -- yes --> V1[version = the entry's]
    I -- no --> V2[version = the running tree's]
    V1 --> Q{X.Y.Z?}
    V2 --> Q
    Q -- no --> U["ok, cannot verify: not a release version"]
    Q -- yes --> CMP[compare with the pin: ok, or fail with today's two texts]
```

## File Structure

| File | Change |
|---|---|
| `scripts/doctor.sh` | `read_rulesets` and `judge_claims` extracted; fetch guard and the `local` branch; `plugins_file` defined before `plugin-pin`; `plugin-pin` uses the installed version; header comments |
| `lib/version.sh` | new `codeo_installed_version` and its header line |
| `tests/doctor-3.test.sh` | local-mode cases rewritten or added; `gate_rows` split; retired-phrase pins |
| `tests/doctor-2.test.sh` | `plugin-pin` cases for the installed plugin |
| `tests/version.test.sh` | `codeo_installed_version` cases |
| `tests/fixtures/doctor-lib.sh` | `GH_RULESET_LIST_ERR` stub switch; `unset CLAUDE_CONFIG_DIR` |
| `docs/gate.md`, `docs/configuration.md`, `docs/troubleshooting.md`, `docs/skills.md`, `docs/setting-up.md`, `docs/release-checklist.md`, `CONTRIBUTING.md` | the local-mode rows and the `plugin-pin` source, as Tasks 5-7 say |
| `changelog.d/491.md` | new |

Test functions in `tests/*.test.sh` are discovered by name; a helper that is not a test is added to the file's `helpers=(…)` array (`tests/doctor-3.test.sh` has one), or it runs as a case.

---

### Task 1: Extract the rulesets read and the claims judgement (no behaviour change)

**Files:** `scripts/doctor.sh`.

- [ ] **Step 1: Baseline.** Run `bash tests/run.sh doctor`. Expected: exit 0 (every doctor file passes before the change).
- [ ] **Step 2: Extract.** In the `else` branch of the ruleset block (lines 786-809 and 872-884 today) move, unchanged, into two functions defined just before the `if [[ $config_ok -eq 0 && … ]]` ruleset block:
  - `read_rulesets` — runs the `fetch_get rulesets` / per-ruleset reads and sets `rs_err`, `rs_all` and, new, `rs_unavail` (empty here; Task 2 sets it);
  - `judge_claims` — the `blocked=$(jq …)` evaluation and its three `report … ruleset-claims` outcomes, reading `rs_all` and `base`. `rl` is assigned inside the `github` branch today (line 816), so `judge_claims` assigns `local rl="$CODEO_PLUGIN_ROOT/lib"` itself; `base` is set at line 211, before either branch, and needs nothing.
  The `github` branch calls them where the code was. Row order and text do not change.
- [ ] **Step 3: Prove it.** `bash tests/run.sh doctor` — Expected: exit 0, the same cases as Step 1. Then `bash tools/shellcheck.sh scripts/doctor.sh` — Expected: exit 0 (use the project's own wrapper, which pins the version).

**Proof of done:** `bash tests/run.sh doctor` → exit 0.

### Task 2: Judge `ruleset-claims` under `gate.mode: local`

**Files:** `tests/fixtures/doctor-lib.sh`, `tests/doctor-3.test.sh`, `scripts/doctor.sh`.

- [ ] **Step 1: Stub switch.** In `tests/fixtures/doctor-lib.sh`, inside the `"api repos/"*"/rulesets")` case, add as its first line: `[[ -z "${GH_RULESET_LIST_ERR:-}" ]] || { echo "$GH_RULESET_LIST_ERR" >&2; exit 1; }`. (`GH_RULESET_LIST_FAIL` stays, and prints `HTTP 403` only.)
- [ ] **Step 2: Rewrite the cases that pin the old behaviour.** In `tests/doctor-3.test.sh`:
  - `gate_rows` becomes the six `not checked` rows (`ruleset ruleset-base ruleset-review ruleset-bypass ruleset-branches ruleset-tags`); `gate_all_skipped` keeps its name and checks those six, then asserts `grep -q '^ok ruleset-claims: no active branch ruleset blocks' <<<"$out"` and that no `ruleset-claims` line says `not checked`.
  - `doctor_gate_local_skips_the_ruleset_reads` is renamed `doctor_gate_local_reads_only_the_rulesets_for_claims`: with `{"mode":"local"}` and `GH_LOG`, the log has no `rules/branches` and does have `rulesets`; the six rows are the exact not-checked lines; `ruleset-claims` is the ok line above; exit 0. Remove its `GH_RULESET_LIST_FAIL=1`.
  - `doctor_gate_user_github_over_a_local_repository`: the `! grep -q 'rules/branches\|rulesets'` becomes `! grep -q 'rules/branches'`.
- [ ] **Step 3: New cases** (all with `gate_cfg '{"mode":"local"}'`; each asserts the six not-checked rows are still present):
  1. `doctor_gate_local_fails_ruleset_claims_when_a_ruleset_blocks_them` — `GH_PREFIXES="refs/heads/**"`: `fail ruleset-claims: issue branches blocks codeo-claim/** and codeo-live/**: it covers them with creation, update, deletion, non_fast_forward or required_signatures`, `rc` 1 (criterion 1). Also `GH_PREFIXES="~ALL" GH_ISSUE_RULES="required_signatures"` fails, and `GH_PREFIXES="~ALL" GH_ISSUE_RULES="pull_request"` is `ok` (the prefix must cover the claim branches, or the case passes without testing anything; the fixture's default prefixes do not).
  2. `doctor_gate_local_claims_fails_when_the_rulesets_cannot_be_read` — `GH_RULESET_LIST_FAIL=1` and `GH_RULESET_FAIL=1` each give `fail ruleset-claims: could not read`; `GH_RULESET_LIST_ERR="gh: API rate limit exceeded (HTTP 403)"` and `GH_RULESET_LIST_ERR="gh: Resource not accessible by integration (HTTP 403)"` each give `fail ruleset-claims: could not read rulesets of acme/widgets: gh: …`; all `rc` 1.
  3. `doctor_gate_local_claims_is_ok_when_rulesets_are_unavailable_on_the_plan` — `GH_RULESET_LIST_ERR="gh: Upgrade to GitHub Pro or make this repository public to enable this feature. (HTTP 403)"`: exactly `ok ruleset-claims: rulesets are not available for acme/widgets, so none blocks codeo-claim/** or codeo-live/**`, `rc` 0. A message with the `Upgrade …` text but no `HTTP 403`, and one with `HTTP 403` and different text, are both `fail`.
  4. `doctor_gate_github_keeps_failing_when_rulesets_are_unavailable_on_the_plan` — committed `{"mode":"github"}` with the same Upgrade message: `fail ruleset-claims: could not read rulesets of acme/widgets`, `rc` 1 (the exception is local-only).
  5. `doctor_gate_local_claims_fails_without_gh` — the same technique `tests/doctor.test.sh:72` uses to run without `gh`: `fail ruleset-claims: gh is not installed`, the six rows `not checked`, `rc` 1.
  6. `doctor_gate_local_user_github_still_judges_claims` — committed `local`, `gate_user '{"mode":"github"}'`, `GH_PREFIXES="refs/heads/**"`: `fail ruleset-claims` (the committed mode decides, not the person's).
- [ ] **Step 4: See them fail.** `bash tests/run.sh doctor-3` — Expected: exit 1, the rewritten and new cases failing with the `not checked, gate.mode is local` line where a judged row is wanted.
- [ ] **Step 5: Implement in `scripts/doctor.sh`.**
  - Fetch guard (line 224 today): always start `rulesets` (when `gh` exists); start `rules` only when `$gate_repo_mode != local`. Update the comment above it.
  - `read_rulesets`: after the list read, when `$fetch_rc -ne 0` and `$rs_list` contains both `HTTP 403` and `Upgrade to GitHub Pro or make this repository public to enable this feature`, set `rs_unavail=1` (as well as `rs_err`).
  - `local` branch: print `ruleset` and the five rows `ok … not checked, gate.mode is local`, in order, then
    ```bash
    if ! command -v gh >/dev/null 2>&1; then report fail ruleset-claims "gh is not installed"
    else
        read_rulesets
        if [[ -n $rs_err && -n $rs_unavail ]]; then
            report ok ruleset-claims "rulesets are not available for $repo, so none blocks codeo-claim/** or codeo-live/**"
        elif [[ -n $rs_err ]]; then report fail ruleset-claims "$rs_err"
        else judge_claims; fi
    fi
    ```
    (`repo` is already `<owner>/<name>`.)
- [ ] **Step 6: Prove it.** `bash tests/run.sh doctor` — Expected: exit 0. `bash tools/shellcheck.sh scripts/doctor.sh` — Expected: exit 0.

**Proof of done:** `bash tests/run.sh doctor` → exit 0 (the shell suite's `filter` is not configured, so the suite's file pattern is the single-test form), and the new cases `doctor_gate_local_claims_is_ok_when_rulesets_are_unavailable_on_the_plan` and `doctor_gate_local_fails_ruleset_claims_when_a_ruleset_blocks_them` appear passing in its output.

### Task 3: `codeo_installed_version`

**Files:** `tests/version.test.sh`, `lib/version.sh`.

- [ ] **Step 1: Failing tests**, in `tests/version.test.sh`, following that file's own case style. Each writes a plugins file and calls `codeo_installed_version <file> <project-root>`:
  1. one `codeo@codeo` user entry `1.3.0` → prints `1.3.0`, returns 0;
  2. a user entry `1.3.0` and a project entry for the root `1.4.0` → `1.4.0`; the same with the project entry for *another* root → `1.3.0`;
  3. only an entry for another root → returns 1, prints nothing;
  4. a key other than `codeo@…` (`codeo-extra@x`, `superpowers@x`) is ignored;
  5. absent file, `not json`, `{}`, `{"plugins":[]}`, an entry without `version` or with `version: ""` → returns 1, prints nothing.
- [ ] **Step 2: See them fail.** `bash tests/run.sh version` — Expected: exit 1, `codeo_installed_version: command not found`.
- [ ] **Step 3: Implement** in `lib/version.sh`, with its line in the file header:
  ```bash
  # codeo_installed_version [plugins-file [project-root]]   print the version of the installed codeo plugin ...
  codeo_installed_version() {
      local f=${1:-${CODEO_PLUGINS_FILE:-${CLAUDE_CONFIG_DIR:-$HOME/.claude}/plugins/installed_plugins.json}} root=${2:-${CODEO_PROJECT_ROOT:-}}
      jq -er --arg root "$root" '
          [.plugins | to_entries[] | select(.key | startswith("codeo@")) | .value[]?
           | select((.version | type) == "string" and (.version | length) > 0)] as $e
          | ([$e[] | select(.projectPath == $root)] + [$e[] | select(has("projectPath") | not)]) | first | .version // empty' "$f" 2>/dev/null || return 1
  }
  ```
  `// empty` matters: without it `first` of an empty list yields `null`, which `jq -e` prints before exiting 1, and `plugin-pin`'s `|| codeo_version` fallback would then capture `null` plus the tree's version. Prints nothing and returns 1 when the file, the key or the version is missing or unreadable (cases 3-5 pin both).
- [ ] **Step 4: Prove it.** `bash tests/run.sh version` — Expected: exit 0.

**Proof of done:** `bash tests/run.sh version` → exit 0.

### Task 4: `plugin-pin` judges the installed plugin

**Files:** `tests/fixtures/doctor-lib.sh`, `tests/doctor-2.test.sh`, `scripts/doctor.sh`.

- [ ] **Step 1: Hermetic fixture.** In `tests/fixtures/doctor-lib.sh`, beside the `HOME` and `XDG_CONFIG_HOME` exports, add `unset CLAUDE_CONFIG_DIR`, with a comment that the plugins file must come from the scratch `HOME` unless a case sets `CODEO_PLUGINS_FILE`. Run `bash tests/run.sh doctor` — Expected: exit 0.
- [ ] **Step 2: Failing tests**, in `tests/doctor-2.test.sh` next to the existing `plugin-pin` cases (line 464 on), each writing `$work/plugins.json` and running with `CODEO_PLUGINS_FILE`:
  1. `doctor_plugin_pin_judges_the_installed_plugin_when_older` — `plugin.ref` set to the running tree's version, installed entry `0.9.0`: `fail plugin-pin: this plugin is 0.9.0 but plugin.ref pins <tree version>; install the pinned release with: curl -fsSL …` and `rc` 1 (criterion 4).
  2. `doctor_plugin_pin_installed_plugin_equal_to_the_pin_is_ok` — pin `v0.9.0`, installed `0.9.0`, tree at its own version: `ok plugin-pin: this plugin is 0.9.0, as plugin.ref pins`.
  3. `doctor_plugin_pin_installed_plugin_newer_than_the_pin` — pin behind: the `the pin is behind, so move it forward` text.
  4. `doctor_plugin_pin_prefers_this_projects_entry` — a user entry equal to the pin and a project entry (for `$PWD`, the fixture's repository root) older: fails; the project entry for another path is ignored.
  5. `doctor_plugin_pin_falls_back_to_the_running_tree` — absent file, bad JSON, no `codeo@` entry: the row is what it is without any file (the existing cases keep proving the texts).
  6. `doctor_plugin_pin_installed_version_that_is_not_a_release` — installed `1.0.14-dev`: `ok plugin-pin: cannot verify, this plugin's version (1.0.14-dev) is not a release version`.
- [ ] **Step 3: See them fail.** `bash tests/run.sh doctor-2` — Expected: exit 1, cases 1, 3, 4 and 6 failing (the row still reads the tree); 2 and 5 may pass by accident, which is why 1 and 4 are the pinned ones.
- [ ] **Step 4: Implement** in `scripts/doctor.sh`:
  - Move `plugins_file=${CODEO_PLUGINS_FILE:-${CLAUDE_CONFIG_DIR:-$HOME/.claude}/plugins/installed_plugins.json}` (line 1092 today) above the `plugin-pin` block; the `superpowers` row keeps using the one variable.
  - In the block, replace the version steps with:
    ```bash
    elif ! running=$(codeo_installed_version "$plugins_file" "$CODEO_PROJECT_ROOT" || codeo_version); then
        report unverified plugin-pin "cannot verify, this plugin's version is unreadable"
    elif [[ ! $running =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
        report unverified plugin-pin "cannot verify, this plugin's version ($running) is not a release version"
    ```
    (`codeo_version_stampable` judges the tree, not `$running`, so it goes from this block.) Every later line is unchanged.
  - Update the comment above the block: the version is the installed plugin's when the installed-plugins file has one, else the running tree's.
- [ ] **Step 5: Prove it.** `bash tests/run.sh doctor` — Expected: exit 0.
- [ ] **Step 6: Other callers.** `grep -ln 'doctor.sh' tests/*.test.sh` lists every file that runs it. Run each with a hostile file: write `{"plugins":{"codeo@codeo":[{"scope":"user","version":"0.0.1"}]}}` to a scratch file and run `CLAUDE_CONFIG_DIR=<its directory, as plugins/installed_plugins.json> bash tests/run.sh <pattern>`. Any file that now fails reads the host's file: give it the same `unset CLAUDE_CONFIG_DIR`.

**Proof of done:** `bash tests/run.sh doctor` → exit 0, and the six `doctor_plugin_pin_*` cases of this task appear passing.

### Task 5: Documentation — the header of `scripts/doctor.sh` and the pin on the retired phrases

**Files:** `scripts/doctor.sh`, `tests/doctor-3.test.sh`.

- [ ] **Step 1: Failing pin.** Add to the `retired` list of `doctor_gate_docs_say_the_committed_mode_decides` the phrases `which nothing runs under \`local\``, `does not do \`doctor\`'s \`ruleset-claims\` check` and `reads no ruleset, whatever`. `bash tests/run.sh doctor-3` — Expected: exit 1, `docs/release-checklist.md still says: which nothing runs under …`.
- [ ] **Step 2: Header comment of `scripts/doctor.sh`** (lines 16-30): `ruleset-claims` is judged under a committed `local` too (reading the rulesets list, not the base branch's rules); the other six are `ok, not checked`; `plugin-pin` compares the installed plugin (the installed-plugins file) with `plugin.ref`, the running tree's version when there is none.

**Proof of done:** `bash tests/run.sh doctor-3` → still exit 1 until Task 6 lands; this task's own check is `grep -c 'reads no ruleset' scripts/doctor.sh` → `0`, and `bash tools/shellcheck.sh scripts/doctor.sh` → exit 0.

### Task 6: Documentation — `gate.md`, `configuration.md`, `release-checklist.md`, `CONTRIBUTING.md`

Each edit is limited to the sentences about the `local`-mode rows.

- [ ] **`docs/gate.md`** (line 76, "Check the setup"): add that under the committed `gate.mode` `local`, `/codeo:doctor` does not read the base branch's rulesets (six `ruleset*` rows say `not checked, gate.mode is local`) but does judge `ruleset-claims`, because a ruleset on `codeo-claim/**` or `codeo-live/**` breaks `/codeo:init` on a local project too; link to the `ruleset-claims` entry of `troubleshooting.md`. It keeps the phrase `the committed \`gate.mode\``.
- [ ] **`docs/configuration.md`** (the `gate.mode` row, line 102): replace "The seven `ruleset` rows … With the committed `gate.mode` `local` they say `not checked, gate.mode is local` and no ruleset is read, because a repository that merges locally is not expected to protect its base branch with rulesets" with: the six rows say `not checked` and the base branch's rules are not read, and `ruleset-claims` is read and judged, because codeo writes `codeo-claim/**` and `codeo-live/**` itself. The `github` sentence is kept.
- [ ] **`docs/release-checklist.md`** (step 5, lines 78-84): "the six `ruleset-*` rows (seven rows) print `ok` with `not checked…`, so `doctor`'s exit 0 proves nothing about the rulesets" becomes: `ruleset` and five `ruleset-*` rows are not checked, `ruleset-claims` is judged, so exit 0 proves only that no ruleset blocks the claim and signal branches; `tools/rulesets.sh check` is still the check of the base branch's rules and compares the live rulesets with `.github/rulesets/`. Delete "and does not do `doctor`'s `ruleset-claims` check, which nothing runs under `local`" (both phrases are pinned by Task 5).
- [ ] **`CONTRIBUTING.md`** (line 77): "Under `local`, `/codeo:doctor` does not read the rulesets, so `bash tools/rulesets.sh check` is the ruleset check here" becomes: `doctor` reads the rulesets only for `ruleset-claims`, so `tools/rulesets.sh check` is the check of the rest; delete the last-but-one sentence "`bash tools/rulesets.sh check` compares the rulesets in `.github/rulesets/` and does not do `doctor`'s `ruleset-claims` check" (the first sentence now says what it said, and says more).

**Proof of done:** `bash tests/run.sh doctor-3 readme` → exit 0 (`doctor_gate_docs_say_the_committed_mode_decides` now passes, and the readme test still passes).

### Task 7: Documentation — `troubleshooting.md`, `skills.md`, `setting-up.md`

- [ ] **`docs/troubleshooting.md`, `**ruleset-claims.**`** (line 436): add under what it is judged: under a committed `gate.mode` `local` only this row is judged; it reads the rulesets list, not the base branch's rules. Then the unreadable answers: `fail … gh is not installed`; `could not read rulesets of <repo>: <gh's message>` (a permission or rate-limit 403 is a failure, fix the cause and run it again); and `ok … rulesets are not available for <repo>, so none blocks …` when GitHub answers 403 with `Upgrade to GitHub Pro or make this repository public to enable this feature` (a private repository on a plan without rulesets). Say this ok is `local`-only: under `github` the same answer fails the rows.
- [ ] **`docs/troubleshooting.md`, `**gate.**`** (line 442): "they read `not checked, gate.mode is local` and no ruleset is read" becomes "six read `not checked, gate.mode is local`, no base-branch rule is read, and `ruleset-claims` is judged". It keeps `the committed \`gate.mode\``.
- [ ] **`docs/troubleshooting.md`, `**plugin-pin.**`** (line 354): the row compares the installed codeo plugin's version (read from the installed-plugins file, the project's own entry before the user's) with `plugin.ref`; with no installed entry, or no readable file, the running plugin's version, as before. A direct `bash scripts/doctor.sh` and `/codeo:doctor` print the same line.
- [ ] **`docs/skills.md`** (the doctor section, lines 377-381): the "Reads and writes" sentence names the installed-plugins file for the `plugin-pin` check as well as `superpowers`; any sentence that says all seven ruleset rows are `not checked` under `local` follows Task 6's wording; the phrase pinned by `doctor_gate_docs_name_the_row` is not changed.
- [ ] **`docs/setting-up.md`** (line 81, and the sample under it): the sentence that says what `ruleset-claims` does on a repository with no rulesets gains one clause: under `local` it is the only ruleset row that is judged. Search `grep -rn 'running plugin' docs README.md CONTRIBUTING.md`; a sentence that says `plugin-pin` reads only the running plugin follows Task 7's wording above; one that is #475's or #490's stays.

**Proof of done:** `bash tests/run.sh doctor-3 readme quickstart` → exit 0; and `grep -n 'no ruleset is read' docs/*.md CONTRIBUTING.md` → no output.

### Task 8: Changelog fragment

- [ ] **`changelog.d/491.md`**, in the format of `changelog.d/495.md` (three header lines, then the bullet): `Config schema: 1 (unchanged)`, `Shared state: none`, `Safe to bump mid-workflow: yes`, then: ``- `/codeo:doctor` judges `ruleset-claims` under a committed `gate.mode` of `local` (the other six `ruleset` rows stay `not checked`), and a direct `bash scripts/doctor.sh` run judges the installed codeo plugin against `plugin.ref`, as `/codeo:doctor` does (#491).``

**Proof of done:** `bash tests/run.sh changelog` → exit 0.

### Task 9: Whole suite and the acceptance criteria

- [ ] **Step 1:** `bash tests/run.sh` — Expected: exit 0, no failing file (criterion 6).
- [ ] **Step 2: Walk the criteria on the real script**, in a scratch copy of this repository's config (`gate.mode: local`), with the stubbed `gh` of `tests/fixtures/doctor-lib.sh` on `PATH` through the cases above; the cases of Tasks 2 and 4 are the record: criterion 1 → `doctor_gate_local_fails_ruleset_claims_when_a_ruleset_blocks_them`; 2 → `doctor_gate_local_reads_only_the_rulesets_for_claims`; 3 → the same case's six exact lines; 4 → `doctor_plugin_pin_judges_the_installed_plugin_when_older`; 5 → Tasks 6-7; 6 → Step 1.
- [ ] **Step 3: Live check on the real repository** (read-only; `kbajpai/codeo` is public and answers normally): `bash scripts/doctor.sh 2>&1 | grep -E 'ruleset|plugin-pin'` — Expected: the six `ok … not checked, gate.mode is local` lines, `ok ruleset-claims: no active branch ruleset blocks codeo-claim/** or codeo-live/**`, and `ok plugin-pin: this plugin is 1.4.0, as plugin.ref pins`.

**Proof of done:** `bash tests/run.sh` → exit 0.

## Tests

Tasks 2, 3 and 4 add seventeen cases (six `doctor_gate_*`, five `codeo_installed_version`, six `doctor_plugin_pin_*`), rewrite three existing `doctor_gate_*` cases and add one stub switch; Task 5 adds three retired phrases to one docs pin. No suite beyond `shell`; no lease, no host task; no invariants document.
