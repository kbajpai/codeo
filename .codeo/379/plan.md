# Issue #379 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/379 |
| Branch | `feat/379-make-codeo-open-attach-vs` |
| Updated | 2026-12-14 |

## Where this stands

Round 2 done: Q7-Q9 answered, the plan approved as written and saved as `docs/plans/2026-12-14-codeo-open-docs-followup-379.md` (unstaged). Nothing is open; the next step is `/codeo:implement`.

## Questions

### Q1 — From a Remote-SSH terminal, how should `codeo open` learn the name your VS Code knows the Docker host by?

**Why it matters:** in a Remote-SSH terminal `code` talks to the VS Code window on your client machine. A plain attach URI would look for the container in the client's Docker. To reach the host's Docker the URI must name the SSH host as the client knows it: `attached-container+<hex>@ssh-remote+<host>`. The script on the host cannot see the alias in your client's `~/.ssh/config`. It sees only its own hostname and the connection's addresses.
**Options:** (a) a variable, `CODEO_SSH_HOST`, that you set once on the host (in your shell profile); in a Remote-SSH terminal without it, `codeo open` stops with one line saying to set it (recommended: never opens a window that fails) · (b) the same variable, with the host's own `hostname` as the guess when it is unset · (c) something else you already use to name the host.

**Answer:**
(a) Use `CODEO_SSH_HOST`; in a Remote-SSH terminal without it set, stop with a one-line message telling the user to set it, rather than guessing the hostname and opening a failing window.

### Q2 — Which machines do you run `codeo open` on, and can the last task be a check you run by hand there?

**Why it matters:** decides which cases the script handles and the verification covers. macOS and Linux with a local Docker need nothing special. A Remote-SSH terminal needs Q1. WSL2 is the open one: `code` there starts Windows VS Code, which finds the container only when Docker Desktop serves both sides. With Docker Engine inside the distribution the URI would need `@wsl+<distribution>` as well. Separately, the lock's host is `container`, so the VS Code check (extensions installed, settings applied, title set, trust prompt shown) has to be a task you run on the host, from a checkout of this branch, as `bash .devcontainer/codeo open <N>`.
**Options:** name the machines (macOS · Linux · Remote-SSH to a Linux host · WSL2 with Docker Desktop · WSL2 with Docker Engine in the distribution), and say yes or no to the hand-run task. Recommended: handle macOS, Linux and Remote-SSH; treat WSL2 like local and file the `@wsl+` case as its own issue if you use Docker Engine there.

**Answer:**
Handle macOS, Linux and Remote-SSH; treat WSL2 like local and file `@wsl+` as a follow-up if Docker Engine inside WSL2 is needed. The engineer's machines: macOS and Remote-SSH to a Linux host. Yes to the final hand-run VS Code verification task on the host (it confirms that an attach reads `devcontainer.metadata` and the exact Remote-SSH URI).

### Q3 — What should `codeo open` do with a container made before this change?

**Why it matters:** a label cannot be added to an existing container, so yours (this one included) stay without `devcontainer.metadata` until rebuilt. `codeo open` can still open them at the right folder with the title set, but no extension or setting arrives.
**Options:** (a) open it anyway and print one note that extensions and settings need `codeo issue <N> --rebuild` (recommended) · (b) refuse until it is rebuilt · (c) open it and say nothing.

**Answer:**
(a) Open pre-existing containers anyway and print one note that extensions and settings need a rebuild (`codeo issue <N> --rebuild` / `codeo home --rebuild`).

### Q4 — One pull request, or two?

**Why it matters:** the work has two halves that could merge apart: `codeo open` for containers (the command, its help, man page, completion and tests), and what a container carries (the label, the Antigravity extension, the window title). They share `codeo-container.sh`, whose template revision and checksum move either way, and the acceptance criteria are judged together.
**Options:** one pull request (recommended) · two, the container half first.

**Answer:**
One pull request.

### Q5 — #366 (`feat/366-run-shellcheck-ci-add-macos`, kbajpai, at `init`) also changes `.devcontainer/codeo`, `templates/containers/.devcontainer/codeo` and `templates/containers.manifest`. How do we proceed?

**Why it matters:** #366's footprint lists the same three files (shellcheck fixes across the command). This plan changes `cmd_open`, the help text and the embedded man page in `codeo`, and the stamp line of each managed file in `templates/containers.manifest`. The edits are in different places, so a merge of the `codeo` files should be clean; the manifest's stamp lines for `codeo` and `codeo-container.sh` are the same lines on both branches and will conflict, and whichever merges second re-runs `bash scripts/containers.sh --stamp` to resolve it.
**Options:** *proceed and coordinate* (recommended: the conflict is mechanical) · *sequence after #366* · *re-scope*.
**Overlap tokens (as `overlap.sh` prints them):** #366 `glob:.devcontainer/codeo`, `glob:templates/containers.manifest`, `glob:templates/containers/.devcontainer/codeo`.

**Answer:**
Proceed and coordinate with #366: different hunks in `codeo`, and whoever merges second resolves the manifest stamp lines mechanically with `bash scripts/containers.sh --stamp` and `--force`.

### Q6 — #367 (`feat/367-use-gtimeout-fallback-across-all`, kbajpai, at `plan`) also changes `.devcontainer/codeo`, `templates/containers/.devcontainer/codeo` and `templates/containers.manifest`. How do we proceed?

**Why it matters:** the same three files as Q5, from #367's timeout fallback in `codeo`. Different hunks of `codeo`; the manifest lines are the same ones, with the same mechanical resolution.
**Options:** *proceed and coordinate* (recommended) · *sequence after #367* · *re-scope*.
**Overlap tokens (as `overlap.sh` prints them):** #367 `glob:.devcontainer/codeo`, `glob:templates/containers.manifest`, `glob:templates/containers/.devcontainer/codeo`.

**Answer:**
Proceed and coordinate with #367: the same mechanical re-stamp resolution in `templates/containers.manifest`.

Draft approval (engineer, 2026-12-13): approved as written, including Task 8's `Shell: bash or zsh` and leaving `devcontainer-start.sh` untouched for Issue B.

### Q7 — #381 (`fix/381-preserve-docker-desktop-cli-plugins`, kbajpai, at `qc`, sent back to `/codeo:plan`) also changes `docs/setting-up.md` and `docs/troubleshooting.md`. How do we proceed?

**Why it matters:** QC round 3 (F17) found pages round 1 never named that still describe `codeo open` as sandbox-only; two of them are in #381's footprint. This round changes one sentence in each: the list of commands that stop on a git-checkout `~/<codename>` in `docs/setting-up.md` (near line 119), and the list of commands behind the `codeo-container:` prefix in `docs/troubleshooting.md` (near line 88). #381's edits are in the `serve` entries, so a merge should be clean.
**Options:** *proceed and coordinate* (recommended: one sentence each, in sections #381 does not touch) · *sequence after #381* · *re-scope* (leave the two pages untrue and file them).
**Overlap tokens (as `overlap.sh` prints them):** #381 `glob:docs/setting-up.md`, `glob:docs/troubleshooting.md`.

**Answer:**
Proceed and coordinate with #381: disjoint one-sentence edits in `docs/setting-up.md` and `docs/troubleshooting.md`.

### Q8 — #373 (`feat/373-review-sh-surface-cause-exit`, kbajpai, at `plan`, waiting for `/codeo:implement`) also changes `docs/troubleshooting.md`. How do we proceed?

**Why it matters:** the same one-sentence edit near line 88 of `docs/troubleshooting.md` as Q7; #373 adds an entry about `review.sh` and (per #381's Q9) counts the page's entries. This round adds no entry, so the count does not move.
**Options:** *proceed and coordinate* (recommended) · *sequence after #373* · *re-scope*.
**Overlap tokens (as `overlap.sh` prints them):** #373 `glob:docs/troubleshooting.md`.

**Answer:**
Proceed and coordinate with #373: no new troubleshooting entry is added, so the entry count is unchanged.

### Q9 — Should this round also change the rebuild note for a container opened with `--override`?

**Why it matters:** QC recorded two non-blocking remarks on the note `codeo open` prints for a container without the metadata label (F14, F21): it suggests `codeo issue <N> --rebuild`, which refuses another owner's container unless `--override` is repeated, and it also prints when `docker inspect` itself fails. Fixing the first means deciding what the note should tell someone who is in another owner's container on an override: rebuild it with `--override`, or ask its owner to. Neither blocks the merge.
**Options:** *leave both for `/codeo:triage`* (recommended: the draft does this; no behaviour is wrong, only a hint incomplete) · *have the note add `--override "<words>"` when `open` was run with one* · *have the note say to ask the owner to rebuild*.

**Answer:**
Leave both (F14, F21) for `/codeo:triage`.

**Draft (round 2):** `.codeo/379/plan-draft.md` — two tasks: the pages (with a guard test), and the jq note. Approve, request changes, or reject, together with the answers above.

Draft approval (engineer, 2026-12-14, round 2): approved as written.

## Notes

- 2026-12-13 — Q1-Q4 answered by the engineer in the conversation; copied above. The draft is `.codeo/379/plan-draft.md`. Task 8 is labelled `Shell: bash or zsh` from the machines named in Q2 (a Mac and a Linux host), not asked as a question; correct it at approval if wrong.
- 2026-12-13 — sources for the design points: VS Code "Attach to a running container" (attach configuration supports `workspaceFolder`, `extensions`, `settings`, `remoteUser`, `postAttachCommand` and port keys; empty window when no folder is set), the Dev Container specification's image metadata section (`devcontainer.metadata` is an array or one object; `workspaceFolder` is not among its listed properties, so the URI carries the folder and the label's copy is there for the acceptance criterion), and https://antigravity.google/docs/ide/extensions/vscode (extension id). VS Code's "Develop on a remote Docker host" page did not load.
- The `engineering:system-design` and `engineering:architecture` skills are not installed here; their structure is applied directly in the draft.

## Outcome

| | |
|---|---|
| Plan | `docs/plans/2026-12-13-codeo-open-attach-vscode-379.md` (unstaged, awaiting the engineer's commit) |
| Shape | a plan under `docs/plans/`; no separate reference document: the choices are in its *Approaches* table |
| Approved | by the engineer, 2026-12-13, as written |

**Decisions.** `codeo open home|<N>` routes a container to a new `open` verb of `codeo-container.sh`, which shares the front half of `shell` (owner gate, `--override` record, start when stopped). The attach is a `--folder-uri vscode-remote://attached-container+<hex>/workspaces/codeo-<N>` URI, so one window load. In an SSH session the URI adds `@ssh-remote+<host>` with `<host>` from `CODEO_SSH_HOST`, required there (Q1). Images get a `devcontainer.metadata` label (`remoteUser`, `workspaceFolder`, extensions, settings, a `postAttachCommand` that runs `window-title.sh`), built by `jq` inside the new image because the host has none. The title is written by `codeo open` and by `postAttachCommand`. The Antigravity extension id is `Google.google-antigravity`. Hosts handled: macOS, Linux, Remote-SSH; WSL2 as local (Q2). Pre-existing containers open with one rebuild note (Q3). One pull request (Q4). The last task is a hand-run check on the engineer's host, because this container has no VS Code.

**Rejected.** A Dockerfile `LABEL`; a client-side attach-configuration file; parsing JSON in bash; requiring `jq` on the host; guessing the SSH host name; removing the `CODEO_CMD_MODE` skip in `devcontainer-start.sh` (Issue B's file).

**Documentation the plan changes.** `.devcontainer/README.md` (command table, cmd-mode paragraph, environment table, a new *Opening a container in VS Code* section with a sequence diagram), `codeo.1`, `lib/issue-start.md`, `changelog.d/379.md`. No wiki module.

**Unconfirmed until Task 8.** That an attach reads `devcontainer.metadata`, and the exact Remote-SSH URI form.

**Intake questions resolved here.** The metadata mechanism, the window-title trigger, URI encoding and the Antigravity extension id, all four left to planning by the issue.

**Overlaps.** #366 and #367 also change `.devcontainer/codeo`, its template copy and `templates/containers.manifest`; both answered *proceed and coordinate* (Q5, Q6). The later merge re-runs `bash scripts/containers.sh --stamp` and `--force`.

### Round 2 — 2026-12-14

(send-back from qc.md round 3)

| | |
|---|---|
| Plan | `docs/plans/2026-12-14-codeo-open-docs-followup-379.md` (unstaged, awaiting the engineer's commit) |
| Shape | a plan under `docs/plans/`: two tasks, no reference document |
| Approved | by the engineer, 2026-12-14, as written |

**Decisions.** QC round 3 found that round 1 named too few pages: `codeo open` of a container changed what four live pages say (`docs/quickstart.md`, `docs/setting-up.md`, `docs/container-templates.md`, `.sbx/README.md`) and left two passages of `.devcontainer/README.md` and one sentence of `docs/troubleshooting.md` untrue. Task 1 corrects them, guarded by one test (`docs_describe_open_of_a_container`) that fails while an old sentence remains, and fixes the last "`CODEO_SSH_HOST` is required" help line. Task 2 makes the `jq` failure note say the file must be plain JSON, because a rebuild never fixes it.

**Rejected.** Editing `docs/dev-environment-sbx-evaluation.md` (a record of a past evaluation); changing the rebuild note for a container opened with `--override`, and its printing when `docker inspect` itself fails (F14, F21: left for `/codeo:triage`, Q9).

**Documentation the plan changes.** `.devcontainer/README.md`, `docs/container-templates.md`, `docs/setting-up.md`, `docs/quickstart.md`, `docs/troubleshooting.md`, `.sbx/README.md`, and the help text of `codeo`. No wiki module.

**Unconfirmed until Task 8** (round 1, still owed): that an attach reads `devcontainer.metadata`, the exact Remote-SSH URI form, and that `Google.google-antigravity` is a live extension id.

**Overlaps.** #381 (`docs/setting-up.md`, `docs/troubleshooting.md`) and #373 (`docs/troubleshooting.md`): both answered *proceed and coordinate* (Q7, Q8); one sentence each, no new entry.

### Footprint

```
files:      .devcontainer/codeo, .devcontainer/codeo-container.sh, .devcontainer/codeo.1, .devcontainer/devcontainer.json, .devcontainer/README.md, templates/containers/.devcontainer/codeo, templates/containers/.devcontainer/codeo-container.sh, templates/containers/.devcontainer/codeo.1, templates/containers/.devcontainer/devcontainer.json, templates/containers.manifest, tests/cmd-mode.test.sh, tests/owner.test.sh, tests/codeo-command.test.sh, tests/devcontainer.test.sh, lib/issue-start.md, changelog.d/379.md, docs/plans/2026-12-13-codeo-open-attach-vscode-379.md, tests/codeo-help.test.sh, docs/container-templates.md, docs/setting-up.md, docs/quickstart.md, docs/troubleshooting.md, .sbx/README.md, docs/plans/2026-12-14-codeo-open-docs-followup-379.md
wiki:       none
exclusive:  none
sequenced:  beside #366 — .devcontainer/codeo, templates/containers/.devcontainer/codeo, templates/containers.manifest (Q5); beside #367 — .devcontainer/codeo, templates/containers/.devcontainer/codeo, templates/containers.manifest (Q6); beside #381 — docs/setting-up.md, docs/troubleshooting.md (Q7); beside #373 — docs/troubleshooting.md (Q8)
```

## Log

- 2026-12-13 — Q1-Q4 raised; engineering:system-design and engineering:architecture unavailable · cost: codeo 1.1.1 · 3m · fable-5-2 120k in + 1.4M cached / 14k out · sonnet-5-5 40k in + 43k cached / 5k out · time: model 2m53s · tools 0m10s · network 0m00s · engineer 0m00s · idle 0m00s · wall 3m03s · on linux-x86_64
- 2026-12-13 — Q1-Q4 answered; draft written to .codeo/379/plan-draft.md; Q5-Q6 raised (overlap with #366, #367) · cost: codeo 1.1.1 · 15m · fable-5-2 124k in + 1.5M cached / 15k out · sonnet-5-5 220k in + 1.5M cached / 36k out · time: model 6m42s · tools 0m19s · network 0m00s · engineer 8m07s · idle 0m00s · wall 15m08s · on linux-x86_64
- 2026-12-13 — planned: docs/plans/2026-12-13-codeo-open-attach-vscode-379.md; engineering:system-design and engineering:architecture unavailable · cost: codeo 1.1.1 · 17m · fable-5-2 124k in + 1.5M cached / 15k out · sonnet-5-5 228k in + 2.9M cached / 43k out · time: model 7m27s · tools 0m32s · network 0m00s · engineer 9m13s · idle 0m00s · wall 17m12s · on linux-x86_64
- 2026-12-14 — Q7-Q9 raised (round 2, send-back from qc.md round 3); engineering skills not needed (no design choice) · cost: codeo 1.1.1 · 2m · fable-5-2 327k in + 1.7M cached / 9k out · time: model 1m29s · tools 0m13s · network 0m00s · engineer 0m00s · idle 0m00s · wall 1m42s · on linux-x86_64
- 2026-12-14 — planned (round 2): docs/plans/2026-12-14-codeo-open-docs-followup-379.md · cost: codeo 1.1.1 · 6m · fable-5-2 330k in + 2.1M cached / 11k out · sonnet-5-5 332k in + 1.1M cached / 5k out · time: model 2m14s · tools 0m38s · network 0m00s · engineer 3m01s · idle 0m00s · wall 5m53s · on linux-x86_64
