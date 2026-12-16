# Issue #402 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/402 |
| Branch | `feat/402-install-codeo-host-command-man` |
| Updated | 2026-12-15 |

## Where this stands

Round 1 done. Both questions answered, the plan approved and written to `docs/plans/2026-12-15-install-host-command-402.md` (unstaged). Next: `/codeo:implement`.

## Questions

### Q1 — Does `install.sh` also install the six helper scripts into the runtime directory?

**Why it matters:** this is the question intake left open. Today the first `codeo` command that needs a helper downloads it lazily (`ensure_home`), and that download comes from `main` with no `SHA256SUMS` check, whatever release the `codeo` beside it is. So after a verified `install.sh --version v1.1.0`, the first `codeo home` would still pair the v1.1.0 command with unverified helpers from `main`, until someone runs `codeo update`. All six helpers are listed in the release's `SHA256SUMS`, so the installer can verify them with the same code that verifies `codeo` and `codeo.1`. The cost of installing them: `install.sh` must know the runtime directory (`$CODEO_HOME`, else `~/codeo`, refused when `~/codeo` is a git checkout), a rule that lives in `codeo` today and that #404 plans to change, so the rule exists in two places until then. The answer adds or removes one task, about ten test cases and a paragraph in `docs/installing.md`.
**Options:**
- **A — all six, verified, at the release tag (recommended).** `codeo-container.sh`, `codeo-sandbox.sh`, `codeo-host.sh`, `codeo-track.sh`, `codeo-serve.sh` and `codeo-pool.sh` go to `${CODEO_HOME:-$HOME/codeo}`. A fresh host and a pool worker are complete and matched after one command, and nothing unverified runs. `~/codeo` being a git checkout stops the run before anything is written, with the message `codeo` itself prints. A release that lacks `codeo-serve.sh` or `codeo-pool.sh` (HTTP 404 under `--version`) skips that file with one note, as `codeo update` does.
- **B — only the four every command runs.** As A without `codeo-serve.sh` and `codeo-pool.sh`, which stay lazy. A pool worker's first `codeo serve` then still fetches two unverified files from `main`.
- **C — none; keep the lazy download.** `install.sh` writes only `~/.local/bin` and `~/.local/share`, as the acceptance criteria list. Smallest, and no second copy of the runtime-directory rule; the docs then say to run `codeo update` after installing to get verified helpers.

**Answer:**
Q1: Option A (install all six helpers verified at the release tag into ${CODEO_HOME:-$HOME/codeo}, skipping 404 helpers on older --version tags with a note). Make sure --plugin-only skips the CODEO_HOME / ~/codeo check and --help lists CODEO_HOME.
(relayed by the engineer in the session, 2026-12-15)

### Q2 — On a plain `install.sh` run where `claude` is installed but `jq`, `git` or `gh` is missing, what happens?

**Why it matters:** the issue settles two cases: no `claude` means the CLI is installed and the plugins are skipped with one note; `--plugin-only` needs all four tools. It does not settle this one. The answer decides what the prerequisite check does in the default mode and which test cases pin it.
**Options:**
- **A — stop with exit 1 before anything is installed (recommended).** A host with `claude` is asking for the plugins, so a missing tool is named, as today, with every missing tool in one run and nothing written. The closing line adds that `--cli-only` installs the host command alone. One rule: the default mode either does everything it set out to do or nothing.
- **B — install the CLI, skip the plugins, exit 0** with one note naming the missing tools. More gets installed, but a run that prints a note and exits 0 can leave a host with `claude` and no plugins without anyone noticing.
- **C — install the CLI, then exit 1** naming the missing tools. The CLI is in place and the exit status still says the run was incomplete.

(`git` is needed in every mode, `--cli-only` included: the release tag is resolved with `git ls-remote`, as `codeo update` does. `--cli-only` on a host without `git` stops with exit 1 either way.)

**Answer:**
Q2: Option A (when claude is present and jq, git or gh is missing, list every missing tool, install nothing, point to --cli-only, and exit 1; when claude is absent on a plain run, missing jq/gh should not block the CLI install). One note on byte comparison: check -L before cmp so a symlink to an identical file is still replaced by a regular file as intended.
(relayed by the engineer in the session, 2026-12-15)

## Notes

Calls made without a question. Each is open to correction in an answer above.

- **The installer does the CLI install itself; it does not call `codeo update`.** Installing a verified `codeo` and then running `codeo update --version <tag>` for the rest would reuse the update code, but `update` behaves by the directory it runs in (in a project that is not codeo's own repository it downloads from that project's base branch and refuses `--version`), older releases have no `--version` or no sums check, and #406 is about to make `update` call `install.sh --plugin-only`. So `install.sh` fetches `SHA256SUMS` and the files itself, with the same rules as `cmd_update`: a 404 for `SHA256SUMS` is one note and the install goes on unverified; any other status, a timeout or another `curl` failure is refused; a file whose hash differs or that the sums omit is refused; neither `sha256sum` nor `shasum` on the host is refused.
- **Nothing is written until everything is downloaded and verified.** Files are staged in a temporary directory, checked (hash, non-empty, `#!` for scripts, `.` for the man page), and only then moved into place, each by a rename from a temporary file in the destination directory. A refusal before that point changes no installed file.
- **Order: the prerequisite check, the release, the CLI, then the plugins.** One release tag is resolved once and used for both. If a plugin step fails after the CLI was installed, the CLI stays and the run exits 1 with claude's last line, as today.
- **Completions are generated by the newly installed `codeo`** (`codeo completion bash` and `zsh`), not downloaded. A release whose `codeo` has no `completion` command, or that has no `codeo.1` (HTTP 404), gets one note per missing piece and the install goes on, as `codeo update` does.
- **"Already installed" is a byte comparison.** A file identical to the release's is left alone; when every CLI file is identical and the plugins are as asked, the run prints `nothing changed` and exits 0. A different `~/.local/bin/codeo`, newer or older, is replaced; one that is a symbolic link is replaced by a regular file, with one note naming the link's old target.
- **The mode flags.** `--cli-only` with `--plugin-only` is a usage error (exit 2), and so is `--cli-only` with `--scope`. `--scope project` in the default mode installs the plugins at project scope and the CLI under `~`, as always. `--cli-only` checks bash 4.3, `git` and `curl` (and `cmp`), never `jq`, `gh` or `claude`. `--plugin-only` checks what the installer checks today and does not need `curl`.
- **Hints, never profile edits.** After a CLI install: when `~/.local/bin` is not on `PATH`, the `export PATH=…` line; when files were newly written, one line that points to the quick start for `MANPATH` and the completion setup. A run that changed nothing prints only the `PATH` hint, when it applies.
- **No `CODEO_RAW_URL` in `install.sh`.** The installer always downloads from `raw.githubusercontent.com/kbajpai/codeo/<tag>`; the tests stub `curl` on `PATH`, as they stub `claude` and `git`.
- **Documentation in scope.** `docs/quickstart.md` step 3 and its fallback section, `docs/installing.md` (requirements, the walk-through, the options, the trust table's row for the installer), and the same one-liner in `.devcontainer/README.md` under *Installing the `codeo` command*. `docs/updating.md` is read for a mention that this change makes wrong. The helper-download lines in `.devcontainer/README.md` and `.sbx/README.md` (running a helper without `codeo`) stay.
- **One pull request.** `install.sh`, its test file and the docs change together.
- **Other workflows in flight** (`inflight.sh --except 402`, 2026-12-15): #359, #416 and #420, all by kbajpai. #416 and #420 are at `init` with nothing changed and no footprint yet, so there is nothing to compare. #359 has an open `plan.md` and no footprint; its notes name `scripts/review.sh`, `scripts/usage.sh`, `scripts/clock.sh` and `skills/init`, none of which this plan touches. No overlap question is raised now; `overlap.sh` runs again once the footprint is written.

## Outcome

**Plan:** `docs/plans/2026-12-15-install-host-command-402.md` — an executable plan under `docs/plans/` (six tasks, each with its own proof; no reference doc, nothing outlives the change). Left unstaged for the engineer's review.

**Decisions.**
- Q1 (engineer): install all six helper scripts, verified, into `${CODEO_HOME:-$HOME/codeo}`; a 404 on `codeo-serve.sh`, `codeo-pool.sh` or the man page is skipped with a note. `--plugin-only` skips the runtime-directory check; `--help` lists `CODEO_HOME`. Rejected: only four helpers, and no helpers (lazy download stays unverified).
- Q2 (engineer): with `claude` present and `jq`, `git` or `gh` missing, name every missing tool, install nothing, point to `--cli-only`, exit 1. With `claude` absent, missing `jq`/`gh` does not block the CLI. Rejected: install the CLI and skip or fail the plugins.
- `install.sh` does the CLI install itself rather than calling `codeo update`, with `cmd_update`'s `SHA256SUMS` rules (404 is a note, any other failure refuses, nothing written before everything verifies).
- `-L` is checked before `cmp`, so a link to an identical file is replaced by a regular file (engineer's note).
- Completions are generated by the staged `codeo`; `/codeo:doctor`'s remedy line and `SHA256SUMS` are untouched.

**Documentation the plan moves:** `docs/quickstart.md`, `docs/installing.md`, `docs/updating.md`, `docs/home-checkout.md`, `README.md`, `.devcontainer/README.md`, plus `changelog.d/402.md`. No wiki module.

**Intake question resolved:** whether `install.sh` pre-populates the helper scripts (Q1: yes).

### Footprint

```
files:      install.sh, tests/install.test.sh, tests/script-help.test.sh, docs/quickstart.md, docs/installing.md, docs/updating.md, docs/home-checkout.md, README.md, .devcontainer/README.md, changelog.d/402.md, docs/plans/2026-12-15-install-host-command-402.md
wiki:       none
exclusive:  none
sequenced:  none
```


## Log

- 2026-12-15 — Q1-Q2 raised · cost: codeo 1.1.1 · 2m · fable-5-2 106k in + 731k cached / 10k out · time: model 1m48s · tools 0m10s · network 0m00s · engineer 0m00s · idle 0m00s · wall 1m58s · on linux-x86_64
- 2026-12-15 — planned: docs/plans/2026-12-15-install-host-command-402.md · cost: codeo 1.1.1 · 40m · fable-5-2 114k in + 989k cached / 12k out · sonnet-5-5 156k in + 1.3M cached / 27k out · time: model 5m03s · tools 0m31s · network 0m00s · engineer 34m37s · idle 0m00s · wall 40m11s · on linux-x86_64
