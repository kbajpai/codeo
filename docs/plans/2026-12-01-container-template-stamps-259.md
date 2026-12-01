# Direction-Aware Container Template Check Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** `/codeo:doctor`'s `containers` check and `containers.sh --check` tell a managed file that is older than the plugin's template (refresh it) from one that is newer (the plugin is behind: move `plugin.ref`) and from one that was edited in place; `containers.sh --force` refuses to overwrite a newer file unless `--allow-downgrade` is given; CI proves this repository's own rendered copies equal its HEAD templates.

**Architecture:** Each managed template source carries a one-line revision stamp, `# codeo-template: <N>` (`.\" codeo-template: <N>` in the man page), that travels through rendering unchanged. A manifest, `templates/containers.manifest`, records each managed file's revision and the hash of its content without the stamp line; `containers.sh --stamp` bumps a revision when the content moved, and a test fails when a template changed without it. `lib/container-stamp.sh` holds the one classifier (`ok | older | newer | edited | missing`) that `--check`, `--force` and doctor all read.

**Tech Stack:** Bash, `jq`, `sha256sum` (or `shasum -a 256`), the shell suite under `tests/` (`bash tests/run.sh [pattern]`).

**Spec:** `.codeo/259/init.md` (the issue, its acceptance criteria) and `.codeo/259/plan.md` (Q1-Q3). No separate reference doc.

## Why the stamp is a revision and not the plugin version

In #196 `main` carried #258's template changes while `.claude-plugin/plugin.json` still said `1.0.14`: the version moves only in the release PR. A version stamp would have been equal on both sides and read as "locally edited". The stamp must change when a template changes, so it is a per-file revision, bumped by `--stamp` and held by a test (Q1).

```mermaid
flowchart TD
    F[managed file in the project] --> E{exists?}
    E -- no --> M[missing]
    E -- yes --> B{bytes equal to the rendered template?}
    B -- yes --> OK[ok]
    B -- no --> S{stamp in the file vs stamp in the template}
    S -- file has no stamp, or lower --> O[older]
    S -- file higher --> N[newer]
    S -- equal --> ED[edited]
    O --> A1["doctor: fail, prints the --force refresh command"]
    M --> A1
    ED --> A2["doctor: fail, locally edited, review the diff first"]
    N --> A3["doctor: ok with a note naming plugin.ref, no --force command"]
    N --> A4["--force: refuses all, writes nothing, exit 1; --allow-downgrade overrides"]
```

## Decisions

| Question | Decision | Rejected |
|---|---|---|
| What the stamp is (Q1) | A revision per managed file in the template source, a manifest and a test that holds the bump | One revision for the whole set (two parallel branches both bump 7 to 8 and merge into a stamp that stands for two contents); the plugin version (equal between releases, the very case in #196) |
| CI guard (Q2) | The existing case `codeos_own_files_match_their_templates` stays; the `tests` job gains a named step running `scripts/containers.sh --check` first | A separate job (not a required check without a ruleset edit) |
| `--force` over a mix (Q3) | A first pass classifies every managed file; any `newer` without `--allow-downgrade` refuses the whole run | Per file (leaves a half-refreshed set of scripts that call each other) |
| `--check` with only `newer` files | Exit 0 and one `containers: newer <path>` line each: the issue says the plugin-behind case is a note, not a failure | Exit 1 |
| Output vocabulary | `containers: ok\|older\|newer\|edited\|missing <path>` replaces `differs` (only `doctor.sh` and two tests read it) | Keeping `differs` and adding a second line |
| Where the stamp sits | Line 2 of each shell file (line 1 stays the shebang, which two tests read), line 1 of `codeo.1` | Appending at the end (a stamp that scrolls out of the first lines is not found by a bounded read) |

Rendering never touches the stamp line (`render` replaces only `@CODENAME@`, `@REPO_SLUG@` and `@BASE_BRANCH@`, none of which occur on it). The seeds (`Dockerfile`, `devcontainer.json`, `.sbx/claude-image`, `.codeo/overlays/*`) are not stamped and not classified. A project file with no stamp, from before this change, is `older`.

## Global Constraints

- **Invariants:** the project configures none (`.invariants` unset), so there is nothing to check this plan against.
- **No shared environment:** `.environment.resource` is unset; no task carries `Needs lease:`, none runs on the engineer's host, and every task is proved in this checkout.
- **Exclusive resource:** the change touches nothing under `skills/**` or `tests/*-skill.test.sh`, so the footprint's `exclusive:` is `none`.
- **Task order:** every task is proved by the suite, in dependency order; nothing needs the environment.
- **Plain bash, `jq`, coreutils:** no new dependency. `lib/container-stamp.sh` does nothing at source time and sources cleanly under `set -euo pipefail`. Hashing goes through one helper that uses `sha256sum` and falls back to `shasum -a 256`.
- **Config schema stays 1.** No key is added; `changelog.d/259.md` says `Config schema: none`.
- **Proof of done:** the `shell` suite has no `filter`, so a task with a test is proved by `bash tests/run.sh <pattern>`, which must exit 0 and report no failing file. A task whose change can reach other files ends with the whole `bash tests/run.sh`. The documentation task is proved by the named doc tests plus the check it names.
- **Documentation moved:** `docs/container-templates.md`, `README.md` (the `containers` troubleshooting entry and its example), `docs/skills.md` (doctor), `docs/updating.md`, `CONTRIBUTING.md`, `changelog.d/259.md`. No wiki module is configured.
- **Out of scope:** releasing v1.0.15 and bumping `plugin.ref`; `codeo update` on the host (it compares `CODEO_VERSION`, not stamps).

## File Structure

| File | Change |
|---|---|
| `lib/container-stamp.sh` | New: managed-file enumeration, `codeo_template_stamp`, `codeo_template_body_hash`, `codeo_template_class` |
| `scripts/containers.sh` | Uses the library; `--stamp`; `--check` classes and exit rule; `--force` refusal; `--allow-downgrade` |
| `templates/containers.manifest` | New: `<revision> <content-hash> <path>` per managed file, sorted by path |
| `templates/containers/.devcontainer/{codeo,codeo-container.sh,codeo-host.sh,codeo-track.sh,codeo.1}`, `templates/containers/.sbx/codeo-sandbox.sh`, `.devcontainer/scripts/*.sh` (8) | A stamp line each (14 files) |
| `.devcontainer/{codeo,codeo-container.sh,codeo-host.sh,codeo-track.sh,codeo.1}`, `.sbx/codeo-sandbox.sh` | This repository's rendered copies, refreshed |
| `scripts/doctor.sh` | The `containers` block reads the classes |
| `tests/container-stamp.test.sh`, `tests/template-manifest.test.sh` | New |
| `tests/containers.test.sh`, `tests/doctor.test.sh` | New cases; two existing cases updated |
| `.github/workflows/ci.yml` | A named `--check` step in `tests` |
| `docs/container-templates.md`, `README.md`, `docs/skills.md`, `docs/updating.md`, `CONTRIBUTING.md`, `changelog.d/259.md` | Documentation |

---

### Task 1: The stamp reader and the classifier

**Files:** Create `lib/container-stamp.sh`, `tests/container-stamp.test.sh`.

- [ ] **Step 1: Write the failing test.** `tests/container-stamp.test.sh`, in the style of `tests/version.test.sh` (a `check name expected actual` helper, `failures` array, `all cases passed`). It sources `lib/container-stamp.sh` and covers:
  - `codeo_template_stamp <file>` prints N for `# codeo-template: 7` on line 2, for `.\" codeo-template: 7` on line 1, and for CRLF; prints nothing and returns 1 for no stamp, `codeo-template: x`, `codeo-template: 7 extra`, and a valid line on line 4 (outside the first 3 lines).
  - `codeo_template_body_hash <file>` is equal for two files that differ only in the stamp number, and different when any other byte differs.
  - `codeo_template_class <rendered> <dest>` prints `missing` (no dest), `ok` (bytes equal), `older` (dest unstamped; dest 1 vs 2), `newer` (dest 3 vs 2), `edited` (equal stamps, different bytes), and `edited` when the template itself has no stamp.
- [ ] **Step 2: Run it and see it fail.** `bash tests/run.sh container-stamp` — expected: fails, `lib/container-stamp.sh: No such file or directory`.
- [ ] **Step 3: Write `lib/container-stamp.sh`.**

```bash
# Template stamps: the revision a managed container file carries, and how a project's copy compares with the plugin's.
# Does nothing when sourced.

# codeo_template_stamp <file>: the revision N from a `# codeo-template: N` or `.\" codeo-template: N` line in the first
# three lines; nothing and exit 1 when there is none or it is not a whole number.
codeo_template_stamp() {
    local n
    n=$(head -n 3 "$1" 2>/dev/null | tr -d '\r' | sed -n 's/^\(# \|\.\\" \)codeo-template: \([0-9][0-9]*\)$/\2/p' | head -n 1)
    [[ -n $n ]] || return 1
    printf '%s\n' "$n"
}

# codeo_template_body <file>: the file without its stamp line.
codeo_template_body() {
    awk 'NR <= 3 && /^(# |\.\\" )codeo-template: [0-9]+\r?$/ && !skipped { skipped = 1; next } { print }' "$1"
}

# codeo_template_body_hash <file>: the sha256 of codeo_template_body.
codeo_template_body_hash() {
    local h
    if command -v sha256sum >/dev/null 2>&1; then h=$(codeo_template_body "$1" | sha256sum); else h=$(codeo_template_body "$1" | shasum -a 256); fi
    printf '%s\n' "${h%% *}"
}

# codeo_template_class <rendered-template> <project-file>: ok | older | newer | edited | missing.
codeo_template_class() {
    local t d
    [[ -f $2 ]] || { echo missing; return 0; }
    if cmp -s "$1" "$2"; then echo ok; return 0; fi
    t=$(codeo_template_stamp "$1") || { echo edited; return 0; }
    d=$(codeo_template_stamp "$2") || { echo older; return 0; }
    if ((d < t)); then echo older; elif ((d > t)); then echo newer; else echo edited; fi
}
```

  Write the stamp numbers with `10#`-safe arithmetic (`((10#$d < 10#$t))`), so `007` is not octal.
- [ ] **Step 4: Prove it.** `bash tests/run.sh container-stamp` exits 0.

**Done when:** `bash tests/run.sh container-stamp` exits 0 and reports no failing file.

### Task 2: `--stamp`, the manifest, and the stamped templates

**Files:** Modify `scripts/containers.sh`; create `templates/containers.manifest`, `tests/template-manifest.test.sh`; modify the 14 managed sources; refresh this repository's six rendered copies.

- [ ] **Step 1: Write the failing tests.**
  - `tests/template-manifest.test.sh`: for every managed source (the loop's file list minus seeds), asserts exactly one stamp line in the first three lines; a manifest line `<revision> <hash> <path>` with the same path; the manifest revision equals the stamp; the manifest hash equals `codeo_template_body_hash`; no manifest line names a file that is not managed. Each failure message ends `run: bash scripts/containers.sh --stamp`.
  - In `tests/containers.test.sh`, a case `stamp_bumps_only_what_changed`: copy `lib/`, `scripts/`, `templates/`, `.devcontainer/scripts/` and `.claude-plugin/` into a scratch plugin root; run its `containers.sh --stamp` (all managed files get revision 1, the manifest is written); change one byte in `templates/containers/.devcontainer/codeo-track.sh`; run `--stamp` again and assert that file's stamp and manifest revision are 2 and every other file's is still 1; run `--stamp` a third time and assert nothing changed (idempotent); put a bumped stamp by hand with an edit and assert `--stamp` leaves it at that number; delete a managed source and assert its manifest line goes. `--stamp` with `--check`, `--force` or `--allow-downgrade` is a usage error (exit 2).
- [ ] **Step 2: Run them and see them fail.** `bash tests/run.sh template-manifest` — expected: fails, no manifest, no stamp lines. `bash tests/run.sh containers` — expected: `stamp_bumps_only_what_changed` fails with a usage error for `--stamp`.
- [ ] **Step 3: Implement `--stamp`.** In `scripts/containers.sh`: source `lib/container-stamp.sh`; move the managed-file enumeration (`find "$tpl_root" … ; find "$CODEO_PLUGIN_ROOT/.devcontainer/scripts" …`) and `is_seed` into the library so there is one list; handle `--stamp` before the project config is read (it edits the plugin's own templates and needs no project config). For each managed source, with `old` = the manifest's revision and hash for its path (0 and none when absent): when `codeo_template_body_hash` differs from the manifest's, or the file has no stamp, set the stamp to `old + 1` (replace the stamp line in place; when there is none, insert it as line 2, or line 1 for `*.1`, as `.\" codeo-template: N`); when the content is unchanged and the stamp is `old`, do nothing; when the content changed and the stamp is already above `old`, keep it. Rewrite the manifest, sorted by path, from the final state. Print `containers: stamped <path> <N>` for each file it changed and `containers: stamp ok` otherwise. Usage line: `containers.sh [--check] [--force [--allow-downgrade]] | --stamp`.
- [ ] **Step 4: Stamp the sources and refresh the copies.** `bash scripts/containers.sh --stamp` (every file reaches revision 1), then `bash scripts/containers.sh --force` from the repository root (this repository's six rendered copies pick up the stamp lines; the generic scripts are their own sources). Review `git diff --stat`: 14 sources plus the six copies and the manifest, one added line each.
- [ ] **Step 5: Prove it.** `bash tests/run.sh template-manifest` and `bash tests/run.sh containers` exit 0 (the second includes `codeos_own_files_match_their_templates`), then the whole `bash tests/run.sh` exits 0 — a stamp line in line 2 must not break a test that reads a file head.

**Done when:** `bash tests/run.sh template-manifest`, `bash tests/run.sh containers` and `bash tests/run.sh` all exit 0.

### Task 3: `--check` classes and the `--force` refusal

**Files:** Modify `scripts/containers.sh`, `tests/containers.test.sh`.

- [ ] **Step 1: Write the failing tests** in `tests/containers.test.sh`, on a project rendered into a scratch directory (`new_project`, then `containers.sh`):
  - `check_classifies_older_newer_edited_missing`: an unstamped copy (strip the stamp line) gives `containers: older <path>`; a copy stamped `9` gives `containers: newer <path>`; an appended byte under the equal stamp gives `containers: edited <path>`; a deleted copy gives `containers: missing <path>`. Exit is 1 for older, edited and missing, and **0 when every non-ok file is newer**. A clean project prints `containers: ok` for every managed file and exits 0.
  - `force_refuses_to_downgrade`: with one file stamped newer, `--force` exits non-zero, prints `containers: newer <path>` and a line on stderr naming `plugin.ref` and `--allow-downgrade`, and **no file in the project changed** (compare a `find … -type f | sort | xargs sha256sum` snapshot before and after, including an older file that would otherwise have been refreshed: Q3).
  - `allow_downgrade_writes`: the same project with `--force --allow-downgrade` exits 0, prints `containers: wrote <path>` for the newer file, and `--check` is clean afterwards.
  - `allow_downgrade_alone_is_a_usage_error`: `--allow-downgrade` without `--force` exits 2; so does `--check --allow-downgrade`.
  - Update `check_reports_a_drifted_script` (the existing `differs` assertion, line 126) to expect `edited`, since the appended line leaves the stamp equal.
- [ ] **Step 2: Run and see them fail.** `bash tests/run.sh containers` — expected: the new cases fail (`differs` still printed, `--allow-downgrade` unknown), and the updated case fails on `edited`.
- [ ] **Step 3: Implement.** In `scripts/containers.sh` the per-file loop calls `codeo_template_class "$tmp" "$dest"`. `--check` prints `containers: <class> <rel>` and exits 1 when any class is `older`, `edited` or `missing`. For `--force`, a first pass over the same list collects every `newer`; when there is one and `--allow-downgrade` was not given, print `containers: newer <rel>` for each on stdout, one stderr line `containers: refusing to overwrite files newer than this plugin's templates; set plugin.ref in .codeo/config.json to a release that carries them, or pass --allow-downgrade to replace them`, write nothing and exit 1. Otherwise the write pass is the current one. Update the header comment: the three classes, the exit rule, the new flags.
- [ ] **Step 4: Prove it.** `bash tests/run.sh containers` exits 0.

**Done when:** `bash tests/run.sh containers` exits 0 and reports no failing file.

### Task 4: Doctor reads the classes

**Files:** Modify `scripts/doctor.sh` (the `containers` block, lines 383-412), `tests/doctor.test.sh`.

- [ ] **Step 1: Write the failing tests** in `tests/doctor.test.sh`, on a rendered project with a pin (the shape of `doctor_fails_containers_without_the_plugin_pin`):
  - **Newer only:** one file stamped `9`: the line starts `ok containers`, names the file and `plugin.ref`, and `--force` appears nowhere in the output.
  - **Older:** one file with its stamp removed: `fail containers`, names the file, and contains `refresh with: bash <plugin>/scripts/containers.sh --force`.
  - **Edited:** an appended byte: `fail containers`, contains `locally edited: <file>`.
  - **Newer plus older:** `fail containers`, names both groups, and **no** `--force` (a refresh would be refused).
  - The pin-gap clause still joins with `; ` (the existing case at line 391 keeps its expectation of the clause, with `differ from the templates` replaced by the new wording).
- [ ] **Step 2: Run and see them fail.** `bash tests/run.sh doctor` — expected: the four new cases fail (doctor still reads `differs`, so an `older` file is not reported).
- [ ] **Step 3: Implement.** Read the lines by class: `older`/`missing` → `older than the plugin's templates or missing: <files>`; `edited` → `locally edited: <files>`; `newer` → `newer than this plugin's templates: <files>; the plugin is behind the project, so set plugin.ref in .codeo/config.json to a release that carries them and update the plugin`. Append `refresh with: bash $CODEO_PLUGIN_ROOT/scripts/containers.sh --force` only when there is an `older`/`missing`/`edited` file and **no** `newer` one, with a note that it overwrites a locally edited file, so its diff comes first. `--check` exit 0 with only `newer` lines is `report ok containers "<the newer clause>"`; any exit 1 is `report fail`. The pin-gap clause is unchanged. Update the header comment's description of the check.
- [ ] **Step 4: Prove it.** `bash tests/run.sh doctor` exits 0.

**Done when:** `bash tests/run.sh doctor` exits 0 and reports no failing file.

### Task 5: The CI step

**Files:** Modify `.github/workflows/ci.yml`.

- [ ] **Step 1: Write the failing check.** `grep -n 'scripts/containers.sh --check' .github/workflows/ci.yml` — expected: no output, exit 1.
- [ ] **Step 2: Add the step** to the `tests` job, before `Run the test suite`:

```yaml
      - name: Check the rendered container files against the templates
        run: bash scripts/containers.sh --check
```

- [ ] **Step 3: Prove it.** The grep above prints the step and exits 0; `bash scripts/containers.sh --check` run from the repository root exits 0; then break a copy (append a line to `.devcontainer/codeo-track.sh`), see the command exit 1 naming `edited .devcontainer/codeo-track.sh`, and restore it with `git checkout .devcontainer/codeo-track.sh`. The criterion "CI fails on a differing rendered copy" is also held by `codeos_own_files_match_their_templates` in the `tests` job.

**Done when:** `grep -n 'scripts/containers.sh --check' .github/workflows/ci.yml` prints the step and `bash scripts/containers.sh --check` exits 0.

### Task 6: Documentation and changelog

**Files:** `docs/container-templates.md`, `README.md`, `docs/skills.md`, `docs/updating.md`, `CONTRIBUTING.md`, `changelog.d/259.md`.

- [ ] **docs/container-templates.md** (under the managed files and the command): the stamp line and where it sits, the manifest, `--stamp`, `--allow-downgrade`; the output line list (`ok`, `older`, `newer`, `edited`, `missing`, `wrote`, `skip`) with the exit rule (0 with only `newer`); the Mermaid classification flowchart from this plan; that `--force` refuses a newer file and writes nothing.
- [ ] **README.md** `containers` troubleshooting (the paragraph at "It fails for any of three causes" and its example line): replace the single `differ from the templates` cause with the three classes and the `newer` note, which is `ok` and says to move `plugin.ref`; replace the example with the new wording. The README's sections are being rewritten by #261: make the smallest edit that keeps the paragraph true, and rebase onto its merge rather than restructure.
- [ ] **docs/skills.md** (doctor): the `containers` line now distinguishes older, edited and newer.
- [ ] **docs/updating.md:** one paragraph in the version-skew section: a project's container files newer than the pinned plugin's are reported as a note, and the fix is a newer `plugin.ref`, never `--force`.
- [ ] **CONTRIBUTING.md:** editing a managed template means running `bash scripts/containers.sh --stamp`, then `--force` to refresh this repository's copies; the suite fails otherwise.
- [ ] **changelog.d/259.md**, in the shape of `changelog.d/256.md`: `Config schema: none`, `Shared state: none`, `Safe to bump mid-workflow: yes`, then one bullet per behavior (the classes, the refusal and `--allow-downgrade`, `--stamp`, the CI step) ending `(#259)`.
- [ ] **Prove it.** `bash tests/run.sh readme`, `bash tests/run.sh skills-doc`, `bash tests/run.sh changelog` exit 0; `grep -n 'differs' docs/container-templates.md README.md` prints nothing about `containers: differs`; and the whole `bash tests/run.sh` exits 0 as the last command of the plan.

**Done when:** `bash tests/run.sh` exits 0.

## Acceptance criteria, by task

| Criterion | Where it is proved |
|---|---|
| Newer files: no `--force` command in doctor, `plugin.ref` named | Task 4, newer-only and newer-plus-older cases |
| Older files: the `--force` refresh command | Task 4, older case |
| Equal stamp, different bytes: locally edited | Task 1 (classifier), Task 3 (`--check`), Task 4 (doctor) |
| `--force` refuses and writes nothing; `--allow-downgrade` writes | Task 3, `force_refuses_to_downgrade` and `allow_downgrade_writes` |
| CI fails when a rendered copy differs from the HEAD template | Task 5, and `codeos_own_files_match_their_templates` |
| Tests cover the three classifications and the refusal | Tasks 1, 3 and 4 |
