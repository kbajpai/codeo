# One `codeo update` installs the man page on a `codeo` that predates it — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** After one `codeo update` run by a `codeo` from before the man page (v1.0.12 and older), the first `codeo` command run afterwards installs `~/.local/share/man/man1/codeo.1`, so no second `codeo update` is needed, and the "run `codeo update` a second time" sentences are gone from the docs.

**Architecture:** The old `codeo` runs its own `cmd_update` to the end and never executes anything it downloads, so no change to the files it downloads can make *that* run fetch the page (verified against `git show v1.0.12:.devcontainer/codeo`: five downloads, no `codeo.1`). The page therefore has to arrive when the new `codeo` first runs. The new `codeo` carries a copy of the page inside itself (a quoted heredoc in a marked block) and, on every command except `update`, writes it to the man directory when nothing is there. No network call, nothing printed, never a failure. A new script, `tools/man-embed.sh`, writes the block from `codeo.1` so the two cannot drift, `tools/release.sh prepare` runs it after it bumps the `.TH` line, and a test pins the block to the page.

**Tech Stack:** bash 4.3+, the repository's `tests/*.test.sh` shell tests, `scripts/containers.sh` (templates, stamps, manifest).

**Spec:** none separate; the decision is under *Decision* below. Issue: https://github.com/kbajpai/codeo/issues/264.

## Decision

**Context.** One `update` must leave the page installed for every older `codeo`, and the old `codeo` cannot be changed.

| Option | What it does | Trade-off |
|---|---|---|
| **A. Embed and write when missing (chosen, Q1)** | The new `codeo` holds the page and writes it on its first command when absent. | About 6.6 KB added to `codeo`. The copy must track `codeo.1`; `tools/man-embed.sh` and a test enforce that. Works offline. |
| B. Download when missing | Same trigger, a `curl` instead of an embedded copy. | An ordinary command makes a network call, retries offline on every run, and after #260 must pick the right release tag. |
| C. Docs only | Keep the second update, reword. | The criterion stays unmet. |

**Consequences.** "Only when missing" (Q2): a page that exists is never touched, so a hand-edited page and a page `update` installed both stay. `update` skips the bootstrap: it installs the page itself and its "same version, files identical" comparison would otherwise see the embedded copy.

**My calls, not yours (check these):**
- The embedded copy leaves out the `codeo-template:` stamp line. The stamp changes at every release, and the stamp's hash covers `codeo`, so including it would be circular. Effect: a page installed by the bootstrap lacks one comment line that a downloaded page has, so the first `codeo update` afterwards says `same version; the files differ from the installed ones` once if the versions match.
- The end-to-end test uses a frozen copy of v1.0.12's `codeo` (49 KB) as a fixture, because that is the only honest proof of "from a `codeo` that predates the man page".
- The bootstrap runs for any command given, including `help`, `--version` and an unknown command, but not for a bare `codeo` (usage error before a command exists).

```mermaid
sequenceDiagram
    participant U as engineer
    participant Old as old codeo (v1.0.12)
    participant New as new codeo
    U->>Old: codeo update
    Old->>Old: downloads 5 scripts, no man page
    Old-->>U: replaces itself with New
    U->>New: any command (help, list, ...)
    New->>New: ~/.local/share/man/man1/codeo.1 missing?
    New-->>U: writes its embedded copy, silently
    U->>New: man codeo
```

## Global Constraints

- **Invariants:** the project configures no invariants document; there is nothing to check against.
- **The bootstrap never fails or speaks.** Whatever goes wrong (no `HOME`, unwritable directory, full disk) the command's own output, stderr and exit status are exactly what they were. `update`'s rule "a man page problem is one stderr note" is unchanged; the bootstrap has no note at all, because it runs on every command.
- **Managed container files.** `templates/containers/.devcontainer/codeo` and `.../codeo.1` are managed templates: edit the template, run `bash tools/man-embed.sh`, then `bash scripts/containers.sh --stamp`, then `bash scripts/containers.sh --force` (CONTRIBUTING.md, *Editing a container template*). The suite fails otherwise (`tests/template-manifest.test.sh`, the own-files case in `tests/containers.test.sh`).
- **No shared environment is configured**, so no task needs a lease, and every task is proved in this checkout with the `shell` suite. `host: container`, so no task runs on the engineer's host.
- **Task order.** Each task's test is written before its code, as `superpowers:test-driven-development` runs it.
- **Documentation.** Pages moved: `docs/updating.md`, `docs/quickstart.md`, `.devcontainer/README.md`, `CONTRIBUTING.md`, `docs/release-checklist.md`, and the man page itself (Task 5). The README no longer carries the sentence (#261 moved it). No wiki module. No existing Mermaid diagram describes this flow, so none changes. `CHANGELOG.md` is not edited; the entry is `changelog.d/264.md`.
- **Not touched:** `SHA256SUMS` (rewritten by `release.sh prepare`; it may lag between releases), `cmd_update`, `install.sh`.
- **#262 and #260** change `cmd_update`, `tests/codeo-command.test.sh`, `codeo.1` and `docs/updating.md` too (Q3: proceed and coordinate). This plan edits `main`, a new function and different paragraphs, so conflicts should be textual and small. A man-page edit by #262 after this merges means running `bash tools/man-embed.sh`; the test says so when it forgets.

## Review Focus

1. `HOME` unset or empty: no output, no error, the command's own status.
2. The man directory cannot be created or written (`~/.local` is a regular file, read-only home): silent, command succeeds, no temporary file left behind.
3. A page already there, even one that differs or is hand-edited: untouched, byte for byte.
4. `codeo update` as the first command: the page it ends with is the downloaded one, not the embedded one, and its output is unchanged.
5. Byte-exact content: the installed page equals `codeo.1` minus its stamp line, trailing newline included, and a page containing the heredoc terminator line cannot be embedded silently.

---

## File Structure

| File | Change | Responsibility |
|---|---|---|
| `tools/man-embed.sh` | create | Writes (or `--check`s) the embedded-page block of the template `codeo` from the template `codeo.1`. |
| `tests/man-embed.test.sh` | create | Cases for the tool, plus "this repository is in sync". |
| `templates/containers/.devcontainer/codeo` | modify | The marked block, `ensure_man_page`, and its call in `main`. |
| `.devcontainer/codeo` | regenerate | Rendered by `containers.sh --force`; never hand-edited. |
| `templates/containers/.devcontainer/codeo.1`, `.devcontainer/codeo.1` | modify, regenerate | Two sentences on the bootstrap. |
| `templates/containers.manifest` | regenerate | `containers.sh --stamp`. |
| `tests/codeo-command.test.sh` | modify | Bootstrap cases and the end-to-end case. |
| `tests/fixtures/codeo-1.0.12` | create | Frozen `codeo` from before the man page. |
| `tools/release.sh`, `tests/release.test.sh` | modify | `prepare` runs `man-embed.sh`. |
| `tests/quickstart.test.sh` | modify | The three docs no longer ask for a second update. |
| `docs/updating.md`, `docs/quickstart.md`, `.devcontainer/README.md`, `CONTRIBUTING.md`, `docs/release-checklist.md` | modify | Documentation. |
| `changelog.d/264.md` | create | The changelog entry. |

---

### Task 1: `tools/man-embed.sh`

**Files:**
- Create: `tools/man-embed.sh`
- Test: `tests/man-embed.test.sh` (create)

**Interfaces:**
- Produces: `bash tools/man-embed.sh [--check] [<root>]`. `<root>` defaults to the repository root and holds `templates/containers/.devcontainer/codeo` and `templates/containers/.devcontainer/codeo.1`. Without `--check` it replaces everything from the line `# man-page: begin` through the line `# man-page: end` (both inclusive) in the `codeo` template with the block below; with `--check` it writes nothing. Exit 0: written, or in sync. Exit 1: `--check` found the block different, the markers are absent or not exactly one pair, or the page contains the line `CODEO_MAN_PAGE`; one `man-embed: <what>` line on stderr, and `--check` failures say `run: bash tools/man-embed.sh`. Exit 2: usage error (`usage: man-embed.sh [--check] [<root>]` on stderr).
- The block, exactly:

```
# man-page: begin (written by tools/man-embed.sh from codeo.1 without its stamp line; do not edit)
codeo_man_page() {
    cat <<'CODEO_MAN_PAGE'
<codeo.1 without its codeo-template stamp line, byte for byte>
CODEO_MAN_PAGE
}
# man-page: end
```

  The stamp line is the one `codeo_template_stamp` reads (`lib/container-stamp.sh`); use `codeo_template_body` from that file to produce the body.

- [ ] **Step 1: Write `tests/man-embed.test.sh` and run it to see it fail.** Header style as in `tests/manpage.test.sh` (a `case_*` function per case, `FAIL <case>: <detail>`, `all cases passed`). Each case builds a scratch root under `mktemp -d` holding the two template files, where the `codeo` fixture is three lines of script around an empty marked block. Cases and assertions:
  - `case_write_embeds_the_page_without_its_stamp`: after `man-embed.sh <root>` exit 0, the lines between `codeo_man_page() {`'s heredoc opener and `CODEO_MAN_PAGE` equal the page minus its `.\" codeo-template: N` line; the stamp text appears nowhere in `codeo`; every line outside the markers is unchanged (`diff` of the outside-marker lines is empty).
  - `case_check_is_green_after_write_and_red_after_a_page_edit`: `--check <root>` exits 0 after the write; after appending a line to `codeo.1` it exits 1 and stderr contains `run: bash tools/man-embed.sh`; the file is unchanged by `--check`.
  - `case_write_is_idempotent`: two writes give byte-identical files.
  - `case_missing_or_doubled_markers_are_refused`: no markers, and two pairs: exit 1, file unchanged.
  - `case_terminator_line_in_the_page_is_refused`: a page with a line `CODEO_MAN_PAGE` exits 1, file unchanged.
  - `case_usage_errors`: an unknown flag, and two roots: exit 2.

  Run: `bash tests/man-embed.test.sh`. Expected: FAIL (`tools/man-embed.sh: No such file`).
- [ ] **Step 2: Implement `tools/man-embed.sh`** with the interface above, in the style of `tools/changelog.sh` (`set -euo pipefail`, a header comment with usage and exit codes, `die`). Build the new file in a temporary file beside the target and `mv -f` it over, so a failure changes nothing.
- [ ] **Step 3: Run it.** Run: `bash tests/man-embed.test.sh`. Expected: `all cases passed`.
- [ ] **Step 4: Commit.** `git add tools/man-embed.sh tests/man-embed.test.sh && git commit -m "feat: add tools/man-embed.sh to embed the man page in the codeo template (#264)"`.

**Proof of done:** `bash tests/man-embed.test.sh` prints `all cases passed` and exits 0.

---

### Task 2: the bootstrap in `codeo`

**Files:**
- Modify: `templates/containers/.devcontainer/codeo` (add the marked block before `main()`, add `ensure_man_page`, call it in `main`)
- Regenerate: `.devcontainer/codeo`, `templates/containers.manifest`
- Modify: `tests/man-embed.test.sh` (one case), `tests/codeo-command.test.sh` (cases below)

**Interfaces:**
- Consumes: Task 1's `bash tools/man-embed.sh` and its block (`codeo_man_page`, printing the page on stdout).
- Produces: `ensure_man_page` in `codeo`: no arguments, no output, always returns 0. When `${HOME:-}` is non-empty and `$HOME/.local/share/man/man1/codeo.1` neither exists nor is a symlink, it creates the directory, writes `codeo_man_page` to a temporary file in that directory, sets mode 644 and moves it into place; any failure is swallowed and the temporary file removed. `main` calls it right after `cur_cmd=$cmd`, except when `$cmd` is `update`.

- [ ] **Step 1: Write the failing tests.** In `tests/codeo-command.test.sh`, in the style of the neighbouring `t_update_*` cases (`cm_setup`/`cm_run`; `HOME` is `$cm_dir/h`). Helper `bootstrap_page`: `$cm_dir/h/.local/share/man/man1/codeo.1`; helper `repo_page_body`: the repository's `.devcontainer/codeo.1` without its first line when that line starts `.\" codeo-template:`.
  - `t_bootstrap_installs_a_missing_man_page`: `cm_setup`, `cm_run help`; status 0, stderr empty, `cmp` of the page with `repo_page_body` succeeds, `stat -c %a` is `644`, no `.codeo-man*` temporary file left in the directory.
  - `t_bootstrap_leaves_an_existing_page`: pre-create the page with `printf 'mine\n'`; after `cm_run list` (the page text is still exactly `mine`).
  - `t_bootstrap_without_home_is_silent`: run the installed `codeo` with `HOME` set to the empty string (follow the `wrap` pattern near line 1793 that runs it with `HOME=`); status and output equal those of the same command with `HOME` set, no file created.
  - `t_bootstrap_unwritable_is_silent`: make `$cm_dir/h/.local` a regular file; `cm_run help` has status 0 and empty stderr, and no temporary file exists beside it.
  - `t_bootstrap_is_skipped_by_update`: `update_setup`, no page present, the curl stub serving `.TH TEST 1` as `codeo.1`; `cm_run update`; the installed page equals that body (not the embedded one).
  
  Also add `case_repo_is_in_sync` to `tests/man-embed.test.sh`: `bash tools/man-embed.sh --check` at the repository root exits 0 (it names `run: bash tools/man-embed.sh` when it does not).
- [ ] **Step 2: Run them to see them fail.** Run: `bash tests/codeo-command.test.sh`. Expected: FAIL on the four new `t_bootstrap_*` cases that need the page (the without-home and unwritable cases pass trivially; they are regression guards). Run: `bash tests/man-embed.test.sh`. Expected: FAIL `case_repo_is_in_sync` (no markers yet).
- [ ] **Step 3: Implement.** In the template `codeo`, above `main()`: an empty marked block (`# man-page: begin ...` / `# man-page: end`, as Task 1 shows; leave the page empty for now), `ensure_man_page` after it with a comment saying what it is for (an older `codeo` cannot fetch the page during its own update, #264) and that it never fails or prints, and the call in `main`: `[[ "$cmd" == update ]] || ensure_man_page`. Use `mktemp "$man_dir/.codeo.1.XXXXXX"` and `trap`-free cleanup (`rm -f` on failure) so it does not disturb `cmd_update`'s traps.
- [ ] **Step 4: Page text.** In both `codeo.1` files (template, then rendered by Step 5), add to the `HOME` entry under `ENVIRONMENT`: `Where \fBcodeo update\fR installs this page: \fB$HOME/.local/share/man/man1\fR. Any other \fBcodeo\fR command installs it there when it is missing.` and under `FILES` an entry for `~/.local/share/man/man1/codeo.1` if one is not already there (read the section first; extend, do not duplicate). `tests/manpage.test.sh` must stay green: it compares the page with the help texts.
- [ ] **Step 5: Embed, stamp, render.** Run, in order: `bash tools/man-embed.sh`, `bash scripts/containers.sh --stamp`, `bash scripts/containers.sh --force`, `bash scripts/containers.sh --check`. Expected: the last prints `containers: ok <path>` for every file and exits 0.
- [ ] **Step 6: Run the tests.** Run: `bash tests/codeo-command.test.sh`, `bash tests/man-embed.test.sh`, `bash tests/manpage.test.sh`, `bash tests/template-manifest.test.sh`, `bash tests/containers.test.sh`. Expected: each prints `all cases passed`. If an existing `update` case now fails because the home directory holds a page it did not expect, the bootstrap ran where it should not: fix the call, not the case.
- [ ] **Step 7: Commit** the template, the rendered copies, the manifest and the tests, by name.

**Proof of done:** `bash tests/codeo-command.test.sh` and `bash tests/man-embed.test.sh` print `all cases passed`, and `bash scripts/containers.sh --check` exits 0.

---

### Task 3: the end-to-end proof from a `codeo` that predates the man page

**Files:**
- Create: `tests/fixtures/codeo-1.0.12`
- Modify: `tests/codeo-command.test.sh`

**Interfaces:**
- Consumes: `update_setup`, `cm_run` and the curl stub from `tests/codeo-command.test.sh`; the bootstrap from Task 2.

- [ ] **Step 1: Freeze the old command.** Run: `git show v1.0.12:.devcontainer/codeo > tests/fixtures/codeo-1.0.12 && chmod 644 tests/fixtures/codeo-1.0.12`. Check: `grep -c 'codeo\.1' tests/fixtures/codeo-1.0.12` prints `0` and `grep -x 'CODEO_VERSION=1.0.12' tests/fixtures/codeo-1.0.12` matches. (If the tag is absent in a shallow clone, the file is already committed; the test never calls git.)
- [ ] **Step 2: Write `t_one_update_from_a_codeo_without_the_man_page_installs_it`.** `update_setup "$current"`; copy the fixture over `$cm_dir/inst/codeo`; serve the repository's current `.devcontainer/codeo` as `$cm_dir/body_codeo`; no page present. Then: `cm_run update` exits 0 and the page still does **not** exist (this pins the premise: the old command cannot fetch it); the installed `inst/codeo` is now the current one (`cmp`); `cm_run help` exits 0; the page now equals `repo_page_body`; a second `cm_run help` leaves it unchanged. Also assert the fixture's own premise: `[[ $(grep -c 'codeo\.1' "$repo/tests/fixtures/codeo-1.0.12") == 0 ]]`.
- [ ] **Step 3: Run it.** Run: `bash tests/codeo-command.test.sh`. Expected: `all cases passed`. To see it can fail, temporarily comment out the `ensure_man_page` call in `main` of `.devcontainer/codeo` and expect this case alone to FAIL; restore it.
- [ ] **Step 4: Commit.**

**Proof of done:** `bash tests/codeo-command.test.sh` prints `all cases passed`, including `t_one_update_from_a_codeo_without_the_man_page_installs_it`.

---

### Task 4: `release.sh prepare` keeps the embedded page current

**Files:**
- Modify: `tools/release.sh` (`cmd_prepare`), `tests/release.test.sh`

**Interfaces:**
- Consumes: `bash tools/man-embed.sh` (Task 1).
- Produces: `prepare` runs `bash tools/man-embed.sh` right after `move_versions` and before `bash scripts/containers.sh --stamp`, so the embedded `.TH` line carries the release's version and date, and the stamp's hash covers the result. A failure restores the tree through the existing `trap`.

- [ ] **Step 1: Write the failing test** in `tests/release.test.sh`, in the style of its existing `prepare` cases: add `tools/man-embed.sh` to the list of tracked paths the scratch repository copies (line ~57), then a case `prepare_embeds_the_new_th_line` that runs a successful `prepare` and asserts that `bash tools/man-embed.sh --check` run in the scratch repository exits 0 and that the template `codeo` contains the new `.TH CODEO 1 "<date>" "codeo <version>"` line. And a case that makes `tools/man-embed.sh` exit 1 in the scratch repository and asserts `prepare` exits 1 and leaves the tree clean (`git status --porcelain` empty).
- [ ] **Step 2: Run it.** Run: `bash tests/release.test.sh`. Expected: FAIL on the two new cases.
- [ ] **Step 3: Implement** the call, with `die` on failure through the existing error path.
- [ ] **Step 4: Run it.** Run: `bash tests/release.test.sh`. Expected: `all cases passed`.
- [ ] **Step 5: Commit.**

**Proof of done:** `bash tests/release.test.sh` prints `all cases passed`.

---

### Task 5: documentation

**Files:**
- Modify: `docs/updating.md` (line ~142), `docs/quickstart.md` (line ~97), `.devcontainer/README.md` (lines ~116 and ~184), `CONTRIBUTING.md` (*Editing a container template*), `docs/release-checklist.md` (the list of what `prepare` changes)
- Test: `tests/quickstart.test.sh`

**Interfaces:** none. Each edit says what the system does now and links to the plan for the why (`docs/plans/2026-12-03-man-page-bootstrap-264.md`).

- [ ] **Step 1: Write the failing test.** In `tests/quickstart.test.sh` add `case_docs_do_not_ask_for_a_second_update`, registered where `case_docs_do_not_describe_the_old_update` is: for `docs/updating.md`, `docs/quickstart.md` and `.devcontainer/README.md`, fail when the file contains `second time`; and fail when `docs/updating.md` or `.devcontainer/README.md` does not contain `man page` together with `first \`codeo\` command` (the replacement wording below). Run: `bash tests/quickstart.test.sh`. Expected: FAIL naming the three files.
- [ ] **Step 2: `docs/updating.md`, `docs/quickstart.md`, `.devcontainer/README.md:116`.** Delete the sentence `An installed \`codeo\` that predates the man page does not fetch it, so run \`codeo update\` a second time to install the page.` and put in its place: `An installed \`codeo\` that predates the man page does not fetch it during that update; the new \`codeo\` it leaves behind carries a copy of the page, and the first \`codeo\` command you run afterwards (any command except \`update\`) writes it to \`~/.local/share/man/man1/codeo.1\` when nothing is there, without a message and without touching a page that exists. So one \`codeo update\` is enough.` Keep each page's own voice and line breaks.
- [ ] **Step 3: `.devcontainer/README.md:184`** (`man codeo` paragraph): add that any `codeo` command installs the page when it is missing.
- [ ] **Step 4: `CONTRIBUTING.md`, *Editing a container template*:** insert `bash tools/man-embed.sh` before `bash scripts/containers.sh --stamp`, and one sentence: the template `codeo` carries a copy of the man page, so editing `codeo.1` means running it; `tests/man-embed.test.sh` fails otherwise.
- [ ] **Step 5: `docs/release-checklist.md`:** in the list of what `prepare` changes, add: the copy of the man page inside the template `codeo`, through `bash tools/man-embed.sh`, run after the `.TH` line moves and before the stamp.
- [ ] **Step 6: Run it.** Run: `bash tests/quickstart.test.sh && bash tests/readme.test.sh`. Expected: `all cases passed` from both.
- [ ] **Step 7: Commit.**

**Proof of done:** `bash tests/quickstart.test.sh` prints `all cases passed`, and `grep -rn 'second time' docs/updating.md docs/quickstart.md .devcontainer/README.md README.md` prints nothing.

---

### Task 6: changelog entry and the full suite

**Files:**
- Create: `changelog.d/264.md`

- [ ] **Step 1: Write the fragment**, header lines first, as `changelog.d/259.md` does: `Config schema: none`, `Shared state: none`, `Safe to bump mid-workflow: yes, with steps: run containers.sh --force to refresh the managed container files (they are older than the plugin's templates until then)`; then the bullets: one `codeo update` now leaves the man page installed even from a `codeo` that predates it, because the new `codeo` writes the copy it carries when the page is missing and does so silently on any command but `update`; `tools/man-embed.sh` keeps that copy equal to `codeo.1` and `release.sh prepare` runs it; the "run it a second time" sentences are removed from `docs/updating.md`, `docs/quickstart.md` and `.devcontainer/README.md`. Each bullet ends `(#264)`.
- [ ] **Step 2: Run the whole suite.** Run: `bash tests/run.sh`. Expected: it ends with its all-passed line and exits 0. Also run `bash scripts/containers.sh --check`. Expected: exit 0.
- [ ] **Step 3: Commit.**

**Proof of done:** `bash tests/run.sh` exits 0.

---

