# Issue #606 — issue

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/606 |
| Branch | none |
| Updated | 2026-12-25 |

## Where this stands

Q1-Q2 answered; the engineer accepted the four corrections. The draft was approved and filed as #606.

## Questions

### Q1 — How clean must `mandoc -T lint` be?

**Why it matters:** the request asks for zero warnings/errors. The page already has none: `mandoc -T lint -W warning`
prints nothing and exits 0. Plain `-T lint` prints 152 lines, all `STYLE: input text line longer than 80 bytes`, and
exits 1. Clearing those means rewrapping the source of nearly every entry, and tests that look for a phrase on one
source line would need care.
**Options:** (a) zero output from plain `-T lint`, STYLE included; the prose is being rewritten anyway
(recommended) · (b) zero at warning level and above, which already holds, so the criterion only guards it.

**Answer:**
(a) zero output from `mandoc -T lint`, STYLE notes included.

### Q2 — May this issue correct the `codeo help` texts too?

**Why it matters:** the help texts have the same gaps as the page. `--worktree`, `--runtime`, `--host` and `--caps`
are in no command's help `OPTIONS`, and `serve --help` also describes `pool.conf` as four fields.
`tests/manpage.test.sh` checks the page against the help `OPTIONS`, which is why it passes today. The request wants
help and page to agree, but puts changes to stdout contracts out of scope, and help is printed on stdout.
**Options:** (a) yes, wording and missing entries in help texts are in scope; behaviour, flags and exit codes are not
(recommended) · (b) no, only `codeo.1` changes, and the help gaps become a follow-up issue.

**Answer:**
(a) yes: fix missing entries and stale wording in the help texts, keeping help, completions and `codeo.1` in sync; behaviour, flags and exit codes unchanged.

## Notes

Corrections to the request, to carry into the draft unless the engineer objects:

- `containers.sh --stamp --force --check` is a usage error: `--stamp` takes no other option. The order is
  `tools/man-embed.sh`, `containers.sh --stamp`, `containers.sh --force`, then `--check`.
- The `codeo serve hosts` columns in the page already match the code. Only the `pool.conf` line is stale: the code
  accepts an optional fifth field, `caps=<c1,c2>`.
- `EXAMPLES` already has `codeo list --verbose`; the other missing examples are missing as described.
- The unescaped hyphens are real, but `mandoc` renders them as ASCII. The typographic hyphen is a `groff` matter, and
  `groff` is not installed in this container, so that rendering was not reproduced.

The two open questions in the request (one page or several; new test guards) were addressed to `/codeo:plan` and go
into the draft as they are.

### Draft

Title: Review and overhaul `codeo(1)` man page for accuracy, completeness, scannability, and roff hygiene
Labels: documentation, priority: medium (effect is limited and `--help` is a partial workaround). No Issue Type.

    ### Description

    Review and overhaul the `codeo(1)` man page (`templates/containers/.devcontainer/codeo.1`, 552 lines at v1.9.0) for accuracy, completeness, scannability and roff hygiene, and correct the matching gaps in the `codeo help` texts.

    ### Motivation / Context

    After the v1.6–v1.9 additions (`codeo project`, `codeo engine`, `--worktree` workspaces, pool capability tags, the `codeo serve hosts` status table, suite-driven `codeo gate`, unified progress output) the page has drifted. Checked at `087a6b95`:

    1. **Missing or misplaced `OPTIONS`**
       - `--worktree`, `--runtime container|worktree`, `--host <name>`, `--caps <c1,c2,...>` and `--plain` appear in synopses or prose but have no `OPTIONS` entry.
       - `--verbose` has two separate `.TP` blocks.
       - The `gate` subcommands `config set/unset/get/show` and `settings --sources` are listed under `OPTIONS` instead of under `codeo gate`.
    2. **Stale descriptions and missing examples**
       - `NAME` and `DESCRIPTION` describe `codeo` as wrapping only the container and sandbox scripts, omitting worktrees, multi-project support, host pools and `codeo gate`.
       - `shell`, `open`, `list` and `rm` prose still says "container or sandbox" although worktrees are supported.
       - The `codeo serve` entry, and `codeo serve --help`, describe `pool.conf` lines as four fields; the code also accepts an optional fifth, `caps=<c1,c2>`.
       - `EXAMPLES` has nothing for `codeo project`, `codeo engine`, `codeo gate`, `codeo serve hosts`, `--worktree`, or `--verbose` on a command other than `list`.
    3. **Readability**
       - `COMMANDS` is a flat list with long prose blocks (`update`, `serve`, `list`, `go`, `gate`) and no `.SS` grouping.
       - `OPTIONS`, `EXIT STATUS`, `ENVIRONMENT` and `FILES` lack consistent ordering and formatting.
    4. **Roff hygiene**
       - Some literal hyphens in flags and filenames are unescaped, which `groff` may render as typographic hyphens that do not copy and paste. This was not reproduced: `groff` is not installed in the dev container, and `mandoc` renders them as ASCII.
       - The progress paragraph uses raw UTF-8 `✓`/`✗`.
       - `mandoc -T lint` prints 152 lines, all `STYLE: input text line longer than 80 bytes`, and exits 1. It prints nothing at warning level and above.
    5. **Help and completions**
       - `--worktree`, `--runtime`, `--host` and `--caps` are in no command's help `OPTIONS`. Completions are generated from those lists, so Tab does not offer these flags either.
       - `tests/manpage.test.sh` compares the page with the help `OPTIONS`, so it passes despite these gaps.

    ### Key Requirements

    1. **Accuracy audit** of `codeo.1` against `templates/containers/.devcontainer/codeo` (`help_text` and every `cmd_*`): every subcommand, flag, exit status, environment variable and file path is documented, with no stale prose. `--verbose` is described once, and the `gate` subcommands move to the `codeo gate` entry.
    2. **Help texts:** add the missing entries and fix stale wording in `codeo help` / `codeo <cmd> --help`, so help, completions and `codeo.1` agree.
    3. **Structure:**
       - Group `COMMANDS` into `.SS` subsections (for example *Daily Workflow*, *Workspaces*, *Projects & Defaults*, *Host Pool & Service*, *Merge Queue*, *Maintenance & Help*).
       - Break long blocks into short paragraphs and sublists (`.IP`, `.RS`/`.RE`).
       - Order `OPTIONS` and `ENVIRONMENT` consistently.
       - Add examples for multi-project, worktree, engine, pool and gate use.
    4. **Roff portability:** literal flags, filenames and env/command literals use `\-`; no raw UTF-8 symbols; copy and paste from `man codeo` works with both `groff`/`man-db` and macOS `mandoc`.
    5. **Template pipeline:** after editing, run `bash tools/man-embed.sh`, `bash scripts/containers.sh --stamp`, `bash scripts/containers.sh --force`, then `bash scripts/containers.sh --check`. Strengthen `tests/manpage.test.sh` where useful.

    ### Acceptance Criteria

    - [ ] Every command, subcommand, flag, exit code, environment variable and file in `codeo` is accurately documented in `codeo.1`, with no duplicate or missing `OPTIONS` entries.
    - [ ] Each command's help text lists every flag that command accepts and describes `pool.conf` as the code reads it; `codeo completion bash|zsh` offers the added flags.
    - [ ] `NAME`, `DESCRIPTION`, command prose and `EXAMPLES` cover worktrees, `codeo project`, `codeo engine`, pool capability tags, the `codeo serve hosts` table and `codeo gate`.
    - [ ] `COMMANDS` is organised with `.SS` subsections, and `man codeo` renders cleanly at 80 columns on Linux and macOS.
    - [ ] `mandoc -T lint` prints nothing, `STYLE` notes included, for both `templates/containers/.devcontainer/codeo.1` and `.devcontainer/codeo.1`.
    - [ ] Literal flags and filenames in the page use `\-`, and it has no raw UTF-8 `✓`/`✗`.
    - [ ] `bash tools/man-embed.sh --check`, `bash scripts/containers.sh --check`, `bash tools/shellcheck.sh`, `bash tests/mac-check.sh` and `bash tests/run.sh` pass.

    ### Out of Scope

    - Changing what `codeo` does: its behaviour, flags and exit codes. Command output is unchanged apart from the help texts and the completions generated from them.
    - Rewriting the Markdown docs under `docs/`, except where a cross-link or summary directly contradicts `codeo.1`.

    ### Open questions

    For `/codeo:plan`:

    - Does `codeo(1)` stay one well-organised page (keeping `tools/man-embed.sh` and single-file installation), or do large groups get their own pages (`codeo-gate(1)`, `codeo-serve(1)`)?
    - Should `tests/manpage.test.sh` guard against unescaped `--flag` hyphens and check that every synopsis flag has an `OPTIONS` entry?

    <!-- codeo: how-to-start -->
    ### How to start this issue

    Start only when the issue is Ready on the project board (or the project has no board). If it is not Ready, run `/codeo:triage` first and mark it Ready. Use whichever path fits your setup. Paths 1 to 5 need the container files that `/codeo:setup --containers` writes; path 6 needs only this checkout.

    1. **From the home container, with the host service installed (usual path).** In `codeo shell home`, start `claude` and run `/codeo:init #<N>`. It cuts the branch, takes the lock and starts the issue's container on a host from the pool. Then run `codeo shell <N>` on the host, and `/codeo:plan` runs there.
    2. **From the home container, without the host service.** Run `/codeo:init #<N>`. It prints the commands to run on the host. Run them there, then `codeo shell <N>`.
    3. **One command from the host.** Run `codeo go <N>`. It needs no host clone and no host `claude` (the prerequisites are in the [Quick start](https://github.com/kbajpai/codeo/blob/main/docs/quickstart.md#1-prerequisites)): it runs in the home container (or in a host home checkout when CODEO_HOME_CLONE names one), starts the issue on a pool host when there is a pool, and prints the container, branch and host.
    4. **Container only, when you already ran `/codeo:init`.** Run `codeo issue <N>`, then `codeo shell <N>`.
    5. **In an sbx sandbox instead of a dev container.** Run `codeo issue <N> --sandbox`, then `codeo shell <N> --sandbox`. `codeo open <N>` opens the container or the sandbox in VS Code.
    6. **A project with no role guard** (just set up with `/codeo:setup`). Run `/codeo:init #<N>` in this checkout. It switches to the issue's branch, takes the lock and hands off to `/codeo:plan` in the same session.

    Then follow the workflow: `/codeo:plan`, `/codeo:implement`, `/codeo:qc`, `/codeo:close`. See the [Quick start](https://github.com/kbajpai/codeo/blob/main/docs/quickstart.md) and [Your first workflow](https://github.com/kbajpai/codeo/blob/main/docs/first-workflow.md).
    <!-- /codeo: how-to-start -->

    ### Reference

    - `templates/containers/.devcontainer/codeo.1`
    - `templates/containers/.devcontainer/codeo` (`help_text`, `cmd_*`, `comp_options`)
    - `tools/man-embed.sh`, `tests/manpage.test.sh`, `tests/man-embed.test.sh`, `tests/completion.test.sh`
    - Related: #415, #526, #591, #594, #597, #601


## Outcome

Filed #606 with `documentation` and `priority: medium`, approved as drafted.

## Log

- 2026-12-25 — Q1-Q2 raised · cost: codeo 1.9.0 · 1m · opus-5-6 103k in + 420k cached / 7k out
- 2026-12-25 — Q1-Q2 answered, draft at the review gate · cost: codeo 1.9.0 · 2m · opus-5-6 104k in + 543k cached / 7k out · sonnet-5-6 107k in + 144k cached / 5k out
- 2026-12-25 — approved and filed as #606 · cost: codeo 1.9.0 · 4m · opus-5-6 104k in + 543k cached / 7k out · sonnet-5-6 116k in + 538k cached / 10k out
