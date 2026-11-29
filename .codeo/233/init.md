# Issue #233 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/233 |
| Branch | `docs/233-make-codeo-command-s-help` |
| Owner | kbajpai |
| Updated | 2026-11-29 |

## Where this stands

Draft, waiting for the engineer's approval at the review gate. Branch `docs/233-make-codeo-command-s-help` will be cut off `main` at `cd4a786cf4cfeadc2cf15b956ca7bcbdbd1fbc4a` in a scratch worktree, pushed create-only as the claim, and the issue assigned to `kbajpai` and moved Ready → In progress. Nothing is on origin yet.

## Questions

None.

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/233 — Make the `codeo` command's help POSIX-like (`--help`, `help <command>`, sectioned help, a man page) and add a quick-start guide |
| State | open · labels `documentation`, `enhancement`, `priority: medium` |
| Branch | `docs/233-make-codeo-command-s-help` off `main` at `cd4a786cf4cfeadc2cf15b956ca7bcbdbd1fbc4a` |
| Board | Ready → In progress |

**Problem.** `codeo` and the scripts it wraps do not answer a request for help the way Linux/POSIX tools do: `codeo issue --help` exits 2 and prints the full list to stderr, `codeo help <command>` ignores the command, `codeo-container.sh --help` exits 2, and there is no man page. Flag meanings, exit codes and `CODEO_*` variables live only in `.devcontainer/README.md`. There is also no single guide from a bare macOS or Linux host to a running `codeo home`. The work is the help, a man page, a quick-start guide and matching docs, with the help text free to change and behaviour and usage-error exit 2 unchanged.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] `codeo --help`, `codeo <command> --help` and `codeo help <command>` print that command's help to stdout and exit 0, for every command `codeo help` lists.
- [ ] That help has the seven sections above.
- [ ] `codeo-container.sh`, `codeo-sandbox.sh` and `install.sh` take `-h` and `--help` the same way, with exit 0.
- [ ] An unknown command or flag exits 2, prints the short usage to stderr, and prints nothing to stdout.
- [ ] `man codeo` shows the page after the documented install line, and `codeo update` refreshes it.
- [ ] `docs/quickstart.md` exists, is linked from the README, and each command in it is one the tool accepts.
- [ ] `bash tests/run.sh` ends `all cases passed`, with the help output, exit codes and man page pinned by tests.

**Out of scope.** Help for the plugin's `scripts/*.sh`; changing what any command does; the release (#234).

**Open at intake.** None. Its Q1-Q6 were answered before filing (dossier `.codeo/233/issue.md`).

## Log

- 2026-11-29 — initialized: branch docs/233-make-codeo-command-s-help off main at cd4a786 · cost: 3m · sonnet-5-5 19k in + 652k cached / 3k out
