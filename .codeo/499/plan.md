# Issue #499 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/499 |
| Branch | `feat/499-enhance-codeo-list-codeo-ls` |
| Updated | 2026-12-19 |

## Where this stands

Round 1, finished. Q1-Q8 are answered, the plan is approved and written (`docs/plans/2026-12-19-codeo-ls-richer-list-499.md`, unstaged), and the footprint is clear of every other workflow except the settled #500 overlap. The next step is `/codeo:implement`.

What the exploration settled, so no question asks it, is below.

What the exploration settled, so no question asks it:

- **The template is the source.** `templates/containers/.devcontainer/codeo` and `codeo.1` are edited; `.devcontainer/codeo` and `codeo.1` are renders of them. Every change ends with `bash tools/man-embed.sh`, `bash scripts/containers.sh --stamp`, `bash scripts/containers.sh --force`. `SHA256SUMS` is release-time only and is not touched.
- **Completion is derived from help text.** An `ls` row in the overview's Commands list plus an `ls` help page gives both shells' completion with no extra code. The OPTIONS row for the new flag must keep two spaces before its description.
- **Nothing parses `codeo list`'s output.** The only consumers are the literal assertions in `tests/codeo-command.test.sh` (about a dozen `t_list_*` cases, all of which change) and the pages named in the plan's documentation tasks: `.devcontainer/README.md`, `docs/quickstart.md`, `.sbx/README.md`, the man page and the in-code help.
- **Read-only state is already available:** `container_label`, `volume_label` and `workspace_mount` (all `docker inspect`), and `docker exec ... git` for a running container. Uptime, stopped age, image creation time, resource use and orphaned volumes have no code today; `docker ps -a`, `docker inspect`, `docker image inspect`, `docker stats --no-stream` and `docker volume ls` would supply them. None of them starts a container.
- **My calls, stated so they can be corrected:** no HOST column now (#383 is out of scope), but the table is built from a column list so one can be added as a single entry; a failed detail read for one row prints `-` in that cell and does not change the exit status, which stays `1` only when docker or sbx fails to list, as today; no `column` command (not on a minimal macOS), widths computed in bash; `docker stats` is read once for all running containers, in `--verbose` only.

## Questions

### Q1 — Is `ls` an alias of `list`, or the primary name?

**Why it matters:** decides how the overview, `codeo help`, completion and the man page present the two names, and which help page carries the text. The overview's Commands list and `tests/completion.test.sh` take one row per name, and `tests/codeo-help.test.sh` requires a command's NAME line to read `codeo <name> - ...`, so `ls` needs its own row and page either way; the question is what they say.
**Options:** `list` stays the documented name and `ls` is a row reading "alias of list" with the same help body under `codeo ls` (man page lists it once, as `codeo list` / `codeo ls`) · `ls` becomes the primary name and `list` the alias · both listed as equals.
**My pick:** the first. Existing docs, hints (`see codeo list` in the `go` failure message) and muscle memory name `list`; `ls` is the shorthand the issue asks for.

**Answer:**
Keep `list` as the documented primary name and make `ls` an alias (with its own overview row, `codeo ls` help page, completion entry, and `codeo list` / `codeo ls` in `codeo.1`).

### Q2 — Which columns does the default output carry, and which belong to `--verbose` / `--full`?

**Why it matters:** the issue leaves the split open and it fixes the table's shape, the tests' literals and the width of a typical terminal line.
**Options:** (a) default `ISSUE  KIND  STATE  UP/AGE  BRANCH  TREE  NAME  WORKSPACE` (container or sandbox name, then the volume, or the sandbox's directory), verbose adds `IMAGE  IMAGE-AGE  RESOURCES  LOCK` plus labels and mounts on detail lines under each row · (b) a narrow default `ISSUE  KIND  STATE  UP/AGE  BRANCH  TREE` with `NAME` and `WORKSPACE` in verbose · (c) your own split.
**My pick:** (a). The acceptance criteria put container name and workspace volume in the default output. For a container the volume has the container's name by construction, so `WORKSPACE` repeats `NAME` there; I would show the volume only when it differs (a sandbox shows its directory, an orphaned volume its own name) and `=` otherwise — say so if you would rather it always print in full.

**Answer:**
(a), with two tweaks:
1. Put `BRANCH` last in the default table — `ISSUE  KIND  NAME  WORKSPACE  STATE  UP/AGE  TREE  BRANCH` — so long branch names don't push short columns off the right edge.
2. In `--verbose` / `--full`, include image freshness (`image-check.sh` match/mismatch/unverifiable on running containers, alongside or instead of `IMAGE-AGE`), `IMAGE`, `RESOURCES`, `LOCK`, and the detail lines (labels, mounts, shared/orphaned volumes). For stopped containers under `--verbose`, show the workspace volume's `codeo.branch` label without starting the container.

### Q3 — Do the caller's `home` container and orphaned volumes show by default?

**Why it matters:** `cmd_list` skips `codeo-<owner>-home` because its name does not end in digits, and `t_list_rows` asserts that. Showing it changes that test and adds a row with no issue number. Orphaned volumes (a workspace volume with no container, left by a failed `rm`) need one more `docker volume ls` and a diff against the containers; a failure of it is a new way for `list` to partly fail.
**Options:** home shown by default, orphaned volumes under `--verbose` only · both by default · both under `--verbose` only (default stays issue-only) · both under a new `--all` flag.
**My pick:** home by default as a row `home` in the `ISSUE` column — it is the caller's own container and the thing people look for when `codeo shell` fails; orphans under `--verbose` only, listed after the issue rows, and a failure to list volumes there is reported on stderr and exits 1 like the other listing failures. Only the caller's own home is shown, never another owner's.

**Answer:**
Show the caller's own `home` container by default (at the top), and list orphaned caller workspace volumes only under `--verbose` / `--full`.

### Q4 — Is a header line always printed, and is the old row format retired outright?

**Why it matters:** no script in the repository parses the output, but a header on every run breaks anyone piping it elsewhere, and the issue gives no stability promise. A flag to drop it adds an OPTIONS row, a test and a man page line.
**Options:** header always, the old format retired · header always, plus `--no-header` · header only when stdout is a terminal.
**My pick:** header always and no extra flag. The output is a table for people (machine-readable output is not asked for, and `codeo ls` of the empty case keeps its single line `no issue containers or sandboxes`). The changelog fragment says the format changed.

**Answer:**
Header always, retiring the old row format outright (keeping the single `no issue containers or sandboxes` line for the empty case).

### Q5 — What does the working-tree state column show?

**Why it matters:** a running container can say a lot (`git status`, unpushed commits, stash) with one `docker exec`; a stopped one can say nothing without being started, which the issue forbids; a sandbox's clone is read on the host, running or not. How much to show decides the one command run per container and the column's width.
**Options:** `clean` / `dirty` only · `clean` / `dirty` plus the count of commits on no remote branch (no fetch, so only against what the clone already knows) · the full set `container_read` gathers (dirty, stash, unpushed).
**My pick:** the second, written `clean`, `dirty`, `clean +2` or `dirty +2`, and `-` for a stopped container. `git status` is run with `--no-optional-locks` so listing never writes to the index, and one `docker exec` per running container, with no timer of its own added.

**Answer:**
`clean` / `dirty` plus unpushed commit count (`clean`, `dirty`, `clean +2`, `dirty +2`), using `git status --no-optional-locks` in the single `docker exec` per running container, and `-` for stopped containers.

### Q6 — What is the "lock summary" in `--verbose`?

**Why it matters:** the acceptance criteria name a lock summary but the issue does not say which lock. The workspace lock (`.codeo/active`: issue, branch, host, user) is a local file; the environment and exclusive-resource leases live on `origin/codeo/intake` and reading them is a network call, which the issue puts out of scope.
**Options:** the workspace lock only, read with `docker exec cat` from a running container or from the sandbox clone · workspace lock plus leases (network) · leases only.
**My pick:** the workspace lock only: `started`, `host` and `user` from `.codeo/active` — `-` when stopped or absent — so `--verbose` stays offline and read-only.

**Answer:**
Workspace lock only (`.codeo/active` — `issue`, `started`, `host`, `user`), `-` when absent or stopped, keeping `--verbose` strictly offline and read-only.

### Q7 — Overlap with #500: both change the launcher template and its manifest

**Why it matters:** #500 (`fix/500-codeo-go-aborts-before-starting`, assignee kbajpai, at plan, waiting for `/codeo:implement`) lists `templates/containers/.devcontainer/codeo`, `.devcontainer/codeo` and `templates/containers.manifest` in its footprint, and so does this plan. The edits are in different functions (`cmd_go` there, `cmd_list` and the help and man text here), so a merge should be textually clean, but the `# codeo-template:` stamp and the manifest's revision and hash lines both move in both branches and conflict whenever they merge second-after-first; they are regenerated, not hand-merged.
**Options:** proceed and coordinate · sequence after #500 · re-scope.
**My pick:** proceed and coordinate. Whichever merges second reruns `bash scripts/containers.sh --stamp` and `--force` and keeps the other's change. Sequencing would hold this issue for an unrelated fix; it is not an `exclusive` resource (the config's only resource is `skill`).

**Answer:**
Proceed and coordinate with `#500` (different functions; whichever merges second re-runs `man-embed.sh`, `containers.sh --stamp`, and `containers.sh --force`).

### Q8 — Overlap with #500, as the overlap check prints it: `glob:.devcontainer/codeo`, `glob:templates/containers.manifest`, `glob:templates/containers/.devcontainer/codeo`

**Why it matters:** `overlap.sh` compares the pushed footprints of #500 (`fix/500-codeo-go-aborts-before-starting`, assignee kbajpai, step plan, waiting for `/codeo:implement`) and this plan, and prints these three globs as shared with #500. Q7 asked about the same files and was answered *proceed and coordinate*, but it named them as paths, so the check cannot tell they are the same overlap; this question names them as it prints them. The answer decides the footprint's `sequenced:` line and nothing else.
**Options:** proceed and coordinate · sequence after #500 · re-scope.
**My pick:** proceed and coordinate, as Q7 answered: the edits are in different functions, and whichever merges second re-runs `bash tools/man-embed.sh`, `bash scripts/containers.sh --stamp` and `bash scripts/containers.sh --force`.

**Answer:**
Proceed & Coordinate.

## Notes

- 2026-12-19 — approved in advance by the command that started this run (carried from init.md; it does not answer any question here).


## Outcome

**Plan:** `docs/plans/2026-12-19-codeo-ls-richer-list-499.md` — a scoped, executable plan (seven tasks, each with its own proof command; no reference doc, since no architectural choice outlives the work). It stays unstaged for review.

**Decisions** (Q1-Q8): `list` stays the documented primary name and `ls` is an alias with its own overview row, help page, completion entry and man-page tag; default table `ISSUE  KIND  NAME  WORKSPACE  STATE  UP/AGE  TREE  BRANCH` with a header always printed and the old row format retired; the caller's own `home` container is the first row; `--verbose` / `--full` (one flag) add `IMAGE  FRESH  RESOURCES  LOCK` before `BRANCH`, `labels:` and `mounts:` detail lines, a stopped container's branch from its volume label, and the caller's orphaned workspace volumes; TREE is `clean`/`dirty` plus unpushed count from one `docker exec` per running container (`-` when stopped); LOCK is the workspace `.codeo/active` only, so verbose stays offline and read-only; proceed beside #500.

**Rejected:** `ls` as the primary name; narrow default with name and workspace only in verbose; orphaned volumes and home under a new `--all`; a `--no-header` flag or header only on a terminal; leases (a network read) in LOCK; an IMAGE-AGE column (needs timestamp arithmetic the launcher has no portable helper for); the `column` command.

**Documentation the plan changes:** `.devcontainer/README.md` (command table row and the `list` paragraph), `docs/quickstart.md`, `.sbx/README.md`, the in-code help and both man pages, and `changelog.d/499.md`. No wiki, no diagram changes.

**Intake questions resolved here:** all three left open at intake — `ls` documented as an alias; the column split above; `home` by default and orphaned volumes under `--verbose`. No existing script parses `codeo list`'s text; only the `t_list_*` assertions in `tests/codeo-command.test.sh`, which Task 1 rewrites.

### Footprint

```
files:      templates/containers/.devcontainer/codeo, templates/containers/.devcontainer/codeo.1, .devcontainer/codeo, .devcontainer/codeo.1, templates/containers.manifest, tests/codeo-command.test.sh, tests/codeo-help.test.sh, tests/manpage.test.sh, tests/completion.test.sh, tests/fixtures/codeo-command-lib.sh, .devcontainer/README.md, .sbx/README.md, docs/quickstart.md, changelog.d/499.md, docs/plans/2026-12-19-codeo-ls-richer-list-499.md
wiki:       none
exclusive:  none
sequenced:  beside #500 — templates/containers/.devcontainer/codeo, .devcontainer/codeo, templates/containers.manifest (Q7, Q8)
```

## Log

- 2026-12-19 — Q1-Q7 raised · cost: codeo 1.4.0 · 4m · fable-5-2 73k in + 541k cached / 4k out · sonnet-5-5 234k in + 1.9M cached / 24k out · time: model 3m24s · tools 0m14s · network 0m00s · engineer 0m00s · idle 0m00s · wall 3m38s · on linux-x86_64
- 2026-12-19 — Q8 raised (overlap with #500) · cost: codeo 1.4.0 · 14m · fable-5-2 73k in + 541k cached / 4k out · sonnet-5-5 274k in + 4M cached / 56k out · time: model 7m02s · tools 0m20s · network 0m17s · engineer 6m14s · idle 0m00s · wall 13m53s · on linux-x86_64
- 2026-12-19 — planned: docs/plans/2026-12-19-codeo-ls-richer-list-499.md · cost: codeo 1.4.0 · 15m · fable-5-2 73k in + 541k cached / 4k out · sonnet-5-5 278k in + 4.6M cached / 59k out · time: model 7m24s · tools 0m22s · network 0m30s · engineer 7m11s · idle 0m00s · wall 15m27s · on linux-x86_64
