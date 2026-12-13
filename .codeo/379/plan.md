# Issue #379 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/379 |
| Branch | `feat/379-make-codeo-open-attach-vs` |
| Updated | 2026-12-13 |

## Where this stands

Round 1. The code and the three design points the issue left to planning have been looked at; no plan is drafted yet. Q1-Q4 below block the draft.

What the plan will propose, unless an answer changes it (these are planning's calls, shown again at the review gate):

- **Routing.** `codeo open home|<N>` in `.devcontainer/codeo` keeps the sandbox path as it is. For a container it asks `pool_holder` first (a remote holder prints one "not supported" line, exit 1, nothing touched), then runs a new `open` verb of `codeo-container.sh`, passing `--override` as `shell` does. `home` takes no `--override`, as with `shell`.
- **The `open` verb** (`codeo-container.sh`, bash 3.2) follows `cmd_shell` step for step: `resolve_name`, `owner_gate`, `commit_override`, `docker start` when stopped, `ensure_record`. It then runs `window-title.sh` in the container and starts VS Code with `--folder-uri vscode-remote://attached-container+<hex>/workspaces/codeo-<N>`, where `<hex>` is the hex of `{"containerName":"/<name>"}`. The folder is in the URI, so there is one window load. The VS Code program is `CODEO_CODE` when set, else `code`, as `codeo-sandbox.sh` already does; with neither reachable it prints the manual steps and exits 1.
- **Metadata.** `docker run` gains a `devcontainer.metadata` container label built from `.devcontainer/devcontainer.json` (`remoteUser`, `workspaceFolder`, `customizations.vscode.extensions` and `.settings`, and a `postAttachCommand` that runs `window-title.sh`). The host has no `jq` (`codeo-container.sh` uses none), so the label is produced by running `jq` in the freshly built image with the file on stdin. The rejected options: a `LABEL` line in the Dockerfile (a second copy of the list that drifts from `devcontainer.json`), and a per-container attach configuration file written into VS Code's own storage on the client (not reachable from a Remote-SSH host).
- **Window title.** Written three times over, each cheap and idempotent: by `codeo open` before VS Code starts, by the label's `postAttachCommand` for a hand attach, and at creation (the cmd-mode skip in `devcontainer-start.sh` goes).
- **Antigravity.** The Marketplace id is `Google.google-antigravity` (the id in the link on Google's own Antigravity documentation page); it is added to `devcontainer.json` and its template.
- **Workspace Trust.** No setting touches it; a test asserts that no `security.workspace.trust` key is in `devcontainer.json` or the label.

Two facts could not be confirmed from documentation and can only be proved against a real VS Code, which this container does not have: that an attach reads the `devcontainer.metadata` label (the specification describes it for created containers only, and VS Code's attach page does not mention it), and the URI form that makes a Remote-SSH window attach to the SSH host's Docker (Q1). The plan will therefore end with a verification task run on your host. Should the label prove not to be read on attach, that task reports it and the plan comes back here.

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

**Answer:**
Proceed and coordinate with #366: different hunks in `codeo`, and whoever merges second resolves the manifest stamp lines mechanically with `bash scripts/containers.sh --stamp` and `--force`.

### Q6 — #367 (`feat/367-use-gtimeout-fallback-across-all`, kbajpai, at `plan`) also changes `.devcontainer/codeo`, `templates/containers/.devcontainer/codeo` and `templates/containers.manifest`. How do we proceed?

**Why it matters:** the same three files as Q5, from #367's timeout fallback in `codeo`. Different hunks of `codeo`; the manifest lines are the same ones, with the same mechanical resolution.
**Options:** *proceed and coordinate* (recommended) · *sequence after #367* · *re-scope*.

**Answer:**
Proceed and coordinate with #367: the same mechanical re-stamp resolution in `templates/containers.manifest`.

Draft approval (engineer, 2026-12-13): approved as written, including Task 8's `Shell: bash or zsh` and leaving `devcontainer-start.sh` untouched for Issue B.

## Notes

### Footprint

```
files:      .devcontainer/codeo, .devcontainer/codeo-container.sh, .devcontainer/codeo.1, .devcontainer/devcontainer.json, .devcontainer/README.md, templates/containers/.devcontainer/codeo, templates/containers/.devcontainer/codeo-container.sh, templates/containers/.devcontainer/codeo.1, templates/containers/.devcontainer/devcontainer.json, templates/containers.manifest, tests/cmd-mode.test.sh, tests/owner.test.sh, tests/codeo-command.test.sh, tests/devcontainer.test.sh, lib/issue-start.md, changelog.d/379.md, docs/plans/2026-12-13-codeo-open-attach-vscode-379.md
wiki:       none
exclusive:  none
sequenced:  beside #366 — .devcontainer/codeo, templates/containers/.devcontainer/codeo, templates/containers.manifest (Q5); beside #367 — .devcontainer/codeo, templates/containers/.devcontainer/codeo, templates/containers.manifest (Q6)
```

- 2026-12-13 — Q1-Q4 answered by the engineer in the conversation; copied above. The draft is `.codeo/379/plan-draft.md`. Task 8 is labelled `Shell: bash or zsh` from the machines named in Q2 (a Mac and a Linux host), not asked as a question; correct it at approval if wrong.
- 2026-12-13 — sources for the design points: VS Code "Attach to a running container" (attach configuration supports `workspaceFolder`, `extensions`, `settings`, `remoteUser`, `postAttachCommand` and port keys; empty window when no folder is set), the Dev Container specification's image metadata section (`devcontainer.metadata` is an array or one object; `workspaceFolder` is not among its listed properties, so the URI carries the folder and the label's copy is there for the acceptance criterion), and https://antigravity.google/docs/ide/extensions/vscode (extension id). VS Code's "Develop on a remote Docker host" page did not load.
- The `engineering:system-design` and `engineering:architecture` skills are not installed here; their structure is applied directly in the draft.

## Outcome

_Pending — written at the hand-off._

## Log

- 2026-12-13 — Q1-Q4 raised; engineering:system-design and engineering:architecture unavailable · cost: codeo 1.1.1 · 3m · fable-5-2 120k in + 1.4M cached / 14k out · sonnet-5-5 40k in + 43k cached / 5k out · time: model 2m53s · tools 0m10s · network 0m00s · engineer 0m00s · idle 0m00s · wall 3m03s · on linux-x86_64
- 2026-12-13 — Q1-Q4 answered; draft written to .codeo/379/plan-draft.md; Q5-Q6 raised (overlap with #366, #367) · cost: codeo 1.1.1 · 15m · fable-5-2 124k in + 1.5M cached / 15k out · sonnet-5-5 220k in + 1.5M cached / 36k out · time: model 6m42s · tools 0m19s · network 0m00s · engineer 8m07s · idle 0m00s · wall 15m08s · on linux-x86_64
